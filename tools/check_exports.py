"""Check the exported PCK directories, resource hashes and desktop bundle structure."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import plistlib
import shutil
import subprocess
from pathlib import Path
from struct import unpack_from
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
PLATFORMS = ('Windows', 'Linux', 'macOS')


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


SHIPPING_FORBIDDEN_BYTES = (
    b'game/replay',
    b'replay_sink',
    b'replay_playing',
    b'present_replay',
    b'open_library',
    b'dive_track',
    b'story_track',
    b'akrep',
    b'AKREPLAY',
    b'AKREPEND',
    b'--verify-replay',
    b'--replay=',
    b'DEV_REPLAY',
    '录像舱'.encode('utf-8'),
    '录制与回放'.encode('utf-8'),
)


def check_pe64(path: Path, label: str) -> None:
    require(path.is_file() and path.stat().st_size > 0, f'Missing Windows binary: {label}')
    pe = path.read_bytes()
    p, = unpack_from('<I', pe, 60)
    require(pe[:2] == b'MZ' and unpack_from('<4sH', pe, p) == (b'PE\0\0', 0x8664),
            f'Expected Windows x64 PE header for {label}')


def check_pe64_authenticode(path: Path, label: str) -> None:
    """Verify PE DataDirectory[4] Certificate Table and osslsigncode signature integrity."""
    pe = path.read_bytes()
    pe_off, = unpack_from('<I', pe, 60)
    opt_off = pe_off + 24
    magic, = unpack_from('<H', pe, opt_off)
    require(magic == 0x020B, f'Expected PE32+ optional header for {label}')
    num_dirs, = unpack_from('<I', pe, opt_off + 108)
    require(num_dirs > 4, f'Missing PE DataDirectory[4] Security Table in {label}')
    cert_off, cert_size = unpack_from('<II', pe, opt_off + 112 + 4 * 8)
    require(cert_off > 0 and cert_size > 0 and cert_off + cert_size <= len(pe),
            f'Missing or malformed Authenticode Certificate Table in {label}')
    dw_len, _w_rev, w_type = unpack_from('<IHH', pe, cert_off)
    require(w_type == 0x0002 and 0 < dw_len <= cert_size,
            f'Unexpected WIN_CERTIFICATE header in {label} (type={hex(w_type)}, len={dw_len}/{cert_size})')

    pub_cer = path.parent / 'PrimoraStudio-CodeSign.cer'
    if pub_cer.is_file():
        cer_bytes = pub_cer.read_bytes()
        require(b'PRIVATE KEY' not in cer_bytes,
                f'Private key material leaked into {pub_cer.name}')

    verify_note = 'PE DataDirectory[4]'
    ossl = shutil.which('osslsigncode')
    if ossl:
        def _run_verify(extra_args: list[str]) -> subprocess.CompletedProcess[str]:
            return subprocess.run(
                [ossl, 'verify', '-ignore-cdp', *extra_args, '-in', str(path)],
                capture_output=True,
                text=True,
                check=False,
            )

        res = _run_verify([])
        ok = res.returncode == 0 and 'Signature verification: ok' in res.stdout
        if ok:
            verify_note = 'osslsigncode ok (trusted CA)'
        else:
            candidates = [pub_cer]
            sign_dir = Path(os.environ.get('WIN_SIGN_DIR', str(Path.home() / '.config/abyssal-kitchen/signing')))
            candidates.append(sign_dir / 'primora_codesign.crt')
            last_err = (res.stdout + '\n' + res.stderr).strip()
            for ca in candidates:
                if ca.is_file():
                    res_ca = _run_verify(['-CAfile', str(ca)])
                    if res_ca.returncode == 0 and 'Signature verification: ok' in res_ca.stdout:
                        ok = True
                        verify_note = f'osslsigncode ok (CAfile={ca.name})'
                        break
                    last_err = (res_ca.stdout + '\n' + res_ca.stderr).strip()
            require(ok, f'Authenticode signature verification failed for {label}:\n{last_err}')
    print(f"Windows · Authenticode PE signature verified ({cert_size} bytes, {verify_note})")


def check_elf64(path: Path, label: str) -> None:
    require(path.is_file() and path.stat().st_size > 0, f'Missing Linux binary: {label}')
    elf = path.read_bytes()
    require(elf[:5] == b'\x7fELF\x02' and unpack_from('<H', elf, 18)[0] == 0x3e,
            f'Expected Linux x86_64 ELF header for {label}')


def check_pack(data, system, shipping=False, demo=False):
    store_build = shipping or demo
    magic, version, major, minor, patch, flags, base, index = unpack_from('<4sIIIIIQQ', data)
    require((magic, version, major, minor, patch) == (b'GDPC', 4, 4, 7, 2), f"{system} unexpected PCK format")
    require(flags & 2 and not (flags & 1), f"{system} expected plain relative pack")
    count, = unpack_from('<I', data, index)
    cursor = index + 4
    files = set()
    steam_cfg = None
    for _ in range(count):
        length, = unpack_from('<I', data, cursor)
        cursor += 4
        path = bytes(data[cursor:cursor + length]).rstrip(b'\0').decode('utf-8')
        cursor += length
        offset, size, checksum, _flags = unpack_from('<QQ16sI', data, cursor)
        cursor += 36
        require(path not in files and offset + base + size <= index, f"Bad PCK entry {path}")
        files.add(path)
        content = data[base + offset:base + offset + size]
        if path.startswith('game/i18n/') and path.endswith('.json'):
            payload = bytes(content)
            if not store_build or path != 'game/i18n/shell.json':
                require(payload == (ROOT / path).read_bytes(), f"{system} outdated language table: {path}")
            table = json.loads(payload)
            require(isinstance(table, dict) and table and all(
                isinstance(row, list) and len(row) == 9 and all(isinstance(value, str) and value.strip() for value in row)
                for row in table.values()
            ), f"{system} incomplete language table: {path}")
            if store_build:
                for token in SHIPPING_FORBIDDEN_BYTES:
                    require(token not in payload, f"{system} store i18n leaked replay token {token!r} in {path}")
        elif path == 'game/steam/steam_config.json':
            steam_cfg = json.loads(bytes(content))
        if store_build and path.endswith('.gdc'):
            raw_gdc = bytes(content)
            for token in SHIPPING_FORBIDDEN_BYTES:
                require(token not in raw_gdc, f"{system} store script {path} leaked replay token {token!r}")
        # MD5 is the integrity field in the Godot PCK format. Releases also ship SHA-256.
        require(hashlib.md5(content, usedforsecurity=False).digest() == checksum, f"{system} corrupt entry {path}")
    require(isinstance(steam_cfg, dict), f"{system} missing game/steam/steam_config.json")
    expected_mode = 'demo' if demo else ('shipping' if shipping else 'dev')
    require(steam_cfg.get('build_mode') == expected_mode,
            f"{system} expected steam_config.json build_mode={expected_mode!r}, got {steam_cfg.get('build_mode')!r}")
    expected = {'project.binary', 'game/main.tscn.remap', 'game/space/planet.gdshader',
                'extensions/port.kitchen.json', 'game/field/atlas.json',
                'game/steam/steam_config.json',
                'game/addons/abyssal_steam/abyssal_steam.gdextension',
                'game/field/images/field-notes.png.import',
                'game/art/strata/currents.png.import', 'game/art/strata/outcrops.png.import'}
    for path in (ROOT / 'game').rglob('*'):
        rel = path.relative_to(ROOT).as_posix()
        if store_build and (rel.startswith('game/replay/') or rel == 'game/i18n/reels.json'):
            continue
        if path.suffix == '.gd':
            expected.add(rel + 'c')
        elif path.parent.name == 'i18n' and path.suffix == '.json':
            expected.add(rel)
        elif path.suffix in {'.import', '.gdshader'} or path.parent.name == 'legal':
            expected.add(rel)
    for font in (ROOT / 'game/assets/fonts').glob('*.import'):
        prefix = '.godot/imported/' + font.stem + '-'
        require(any(f.startswith(prefix) and f.endswith('.fontdata') for f in files),
                f"{system} missing font payload: {font.stem}")
    require(not expected - files, f"{system} missing {sorted(expected - files)}")
    internal = {'tests', 'tools', 'docs', 'build', 'artifacts', '.impeccable', 'replays', 'native'}
    leaks = [p for p in files if p.split('/', 1)[0].casefold() in internal
             or p.casefold().endswith('.akrep')]
    require(not leaks, f"{system} packaged development files or external replays: {leaks}")
    if store_build:
        replay_entries = [p for p in files if p.startswith('game/replay/') or p == 'game/i18n/reels.json']
        require(not replay_entries, f"{system} store build still contains replay entries: {replay_entries}")
    mode_tag = 'demo (0 replay code)' if demo else ('shipping (0 replay code)' if shipping else 'dev')
    print(f"{system} [{mode_tag}] · {count} resources verified, including {sum(p.endswith('.gdc') for p in files)} scripts")
    return files


def check_mac(archive, review=False, shipping=False, demo=False):
    """Read ad-hoc signatures. This does not assess Gatekeeper or replace native testing."""
    find = lambda ending: next(name for name in archive.namelist() if name.endswith(ending))
    info_path = find('.app/Contents/Info.plist')
    folder = info_path.rsplit('/', 1)[0] + '/'
    info_bytes = archive.read(info_path)
    info = plistlib.loads(info_bytes)
    identifier = 'game.abyssalkitchen.tides.review' if review else 'game.abyssalkitchen.tides'
    require(info.get('CFBundleIdentifier') == identifier and info.get('NSHighResolutionCapable'),
            'Bundle identifier or high resolution support missing')
    manifest = archive.read(folder + '_CodeSignature/CodeResources')
    signed = plistlib.loads(manifest)['files2']
    for name, entry in signed.items():
        if 'hash2' in entry:
            require(hashlib.sha256(archive.read(folder + name)).digest() == entry['hash2'],
                    f"Invalid bundle resource hash for {name}")
    binary = folder + 'MacOS/' + info['CFBundleExecutable']
    require((archive.getinfo(binary).external_attr >> 16) & 0o111, 'Mac executable bit missing')
    image = archive.read(binary)
    require(unpack_from('>II', image) == (0xCAFEBABE, 2), 'Expected a universal Mach-O')
    found = set()
    for i in range(2):
        arch, _, start, size, _ = unpack_from('>IIIII', image, 8 + i * 20)
        found.add(arch)
        part = memoryview(image)[start:start + size]
        require(unpack_from('<II', part) == (0xFEEDFACF, arch), 'Bad Mach-O header')
        pos = 32
        signed_pages = 0
        for _ in range(unpack_from('<I', part, 16)[0]):
            cmd, length = unpack_from('<II', part, pos)
            if cmd == 0x1D:  # LC_CODE_SIGNATURE
                offset, span = unpack_from('<II', part, pos + 8)
                sig = part[offset:offset + span]
                magic, _, slots = unpack_from('>III', sig)
                require(magic == 0xFADE0CC0, 'Missing signature blob')
                for j in range(slots):
                    slot, = unpack_from('>I', sig, 16 + j * 8)
                    if unpack_from('>I', sig, slot)[0] != 0xFADE0C02:
                        continue
                    cd = sig[slot:]
                    _, _, _, flags, where, _, _, pages, limit, hash_size, algo, _, shift = unpack_from('>9I4B', cd)
                    if algo != 2:
                        continue
                    require(flags & 2 and limit == offset and hash_size == 32, 'Expected ad-hoc SHA-256 signature')
                    page_size = 1 << shift
                    require(pages == (limit + page_size - 1) // page_size, 'Invalid code directory length')
                    for k in range(pages):
                        digest = hashlib.sha256(part[k * page_size:min(limit, (k + 1) * page_size)]).digest()
                        entry = where + k * hash_size
                        require(digest == cd[entry:entry + hash_size], f"Bad Mach-O code page {k}")
                    for key, raw in [(1, info_bytes), (3, manifest)]:
                        entry = where - key * hash_size
                        require(hashlib.sha256(raw).digest() == cd[entry:entry + hash_size], 'Bad Mac bundle seal')
                    signed_pages = pages
            pos += length
        require(signed_pages, "Missing SHA-256 ad-hoc signature")
        print(f"macOS · architecture {hex(arch)} · {signed_pages} code pages and bundle seals verified")
    require(found == {0x0100000C, 0x01000007}, 'Universal executable incomplete')
    return check_pack(archive.read(find('.pck')), 'macOS', shipping=shipping, demo=demo)


def check_exports(build, review=False, platforms=PLATFORMS, shipping=False, demo=False):
    require(platforms and set(platforms) <= set(PLATFORMS), 'Invalid desktop targets')
    require(not (shipping and demo), '--shipping and --demo cannot be combined')
    store_build = shipping or demo
    inventories = []
    if 'Windows' in platforms:
        win = build / 'Windows'
        check_pe64(win / 'AbyssalKitchen.exe', 'Windows/AbyssalKitchen.exe')
        if os.environ.get('SKIP_WIN_SIGN', '0') != '1':
            check_pe64_authenticode(win / 'AbyssalKitchen.exe', 'Windows/AbyssalKitchen.exe')
        check_pe64(win / 'abyssal_steam.windows.x86_64.dll', 'Windows/abyssal_steam.windows.x86_64.dll')
        check_pe64(win / 'steam_api64.dll', 'Windows/steam_api64.dll')
        if store_build:
            require(not (win / 'steam_appid.txt').exists(), 'Store/Demo Windows build must not include steam_appid.txt')
        inventories.append(check_pack((win / 'AbyssalKitchen.pck').read_bytes(), 'Windows', shipping=shipping, demo=demo))
    if 'Linux' in platforms:
        lin = build / 'Linux'
        elf_path = lin / 'AbyssalKitchen.x86_64'
        check_elf64(elf_path, 'Linux/AbyssalKitchen.x86_64')
        check_elf64(lin / 'libabyssal_steam.linux.x86_64.so', 'Linux/libabyssal_steam.linux.x86_64.so')
        check_elf64(lin / 'libsteam_api.so', 'Linux/libsteam_api.so')
        if store_build:
            require(not (lin / 'steam_appid.txt').exists(), 'Store/Demo Linux build must not include steam_appid.txt')
        elf = elf_path.read_bytes()
        length, magic = unpack_from('<Q4s', elf, len(elf) - 12)
        require(magic == b'GDPC', 'Linux embedded PCK footer missing')
        inventories.append(check_pack(memoryview(elf)[-12 - length:-12], 'Linux', shipping=shipping, demo=demo))
    if 'macOS' in platforms:
        with ZipFile(build / 'macOS/AbyssalKitchen.zip') as archive:
            inventories.append(check_mac(archive, review, shipping=shipping, demo=demo))
    require(all(files == inventories[0] for files in inventories), 'Different resource inventories')
    extra = {name for name in inventories[0] if name.startswith("review/")}
    expected = {f'review/voyage-{n}.sav' for n in (1, 2, 3)} | {'review/shortcuts.gdc', 'review/shortcuts.gd.remap', 'review/well/voyage-1.sav'}
    require(extra == (expected if review else set()), 'Unexpected review data in pack')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('build', type=Path, nargs='?', default=ROOT / 'build')
    parser.add_argument('--platform', nargs='+', choices=PLATFORMS, default=PLATFORMS)
    parser.add_argument('--review', action='store_true')
    parser.add_argument('--shipping', action='store_true')
    parser.add_argument('--demo', action='store_true')
    opts = parser.parse_args()
    check_exports(opts.build, opts.review, opts.platform, opts.shipping, opts.demo)
