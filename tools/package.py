"""Build offline desktop archives with notices, verify them, and write SHA-256 hashes."""
from __future__ import annotations

import argparse
import hashlib
import re
import stat
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
from check_exports import ROOT, PLATFORMS, check_exports, require


def project_label():
    project = (ROOT / 'project.godot').read_text(encoding='utf-8')
    match = re.search(r'^config/version="0\.(\d+)\.\d+"', project, re.MULTILINE)
    require(match, 'Expected milestone version in project.godot')
    return 'AbyssalKitchen-M' + match.group(1)


LABEL = project_label()
SUFFIXES = {'Windows': 'Windows-x64', 'Linux': 'Linux-x64', 'macOS': 'macOS-universal'}


def put(archive, name, payload, executable=False):
    info = ZipInfo(name, (2026, 12, 17, 0, 0, 0))
    info.create_system = 3
    info.compress_type = ZIP_DEFLATED
    info.external_attr = (stat.S_IFREG | (0o755 if executable else 0o644)) << 16
    archive.writestr(info, payload, compresslevel=6)


def include(path):
    return path.is_file() and not path.is_symlink() and not any(
        name.startswith('.') or name=='__pycache__' for name in path.relative_to(ROOT).parts
    ) and path.suffix not in ('.tmp','.pyc','.log')


def add_source(archive):
    files = [ROOT / f for f in ('project.godot','export_presets.cfg','.gitignore','README.md',
                                 'DESIGN.md','PRODUCT.md','.impeccable/design.json')]
    for folder in ('game','docs','tests','tools','extensions','native'):
        if (ROOT / folder).exists():
            files.extend(p for p in (ROOT / folder).rglob('*') if include(p))
    for path in sorted(files):
        put(archive, LABEL+'/'+path.relative_to(ROOT).as_posix(),path.read_bytes(),path.suffix=='.sh')
    require(LABEL+'/game/main.tscn' in archive.namelist(), 'Source missing main scene')


def replay_files(root):
    """Only the player-facing replay data and optional readme may ship."""
    if root is None:
        return {}
    require(root.is_dir() and not root.is_symlink(), f'Invalid replay folder: {root}')
    files = {}
    names = set()
    tracks = notes = 0
    for path in sorted(root.rglob('*')):
        rel = path.relative_to(root)
        if any(part.startswith('.') for part in rel.parts):
            continue
        require(not path.is_symlink() and not any(
            ':' in part or '\\' in part or part.endswith((' ', '.')) for part in rel.parts
        ), f'Invalid replay path: {rel}')
        if path.is_dir():
            require(len(rel.parts) == 1, f'Too many replay subfolders: {rel}')
            continue
        require(path.is_file() and path.stat().st_size > 0, f'Missing replay data: {rel}')
        if path.suffix == '.akrep':
            tracks += 1
        elif path.suffix.lower() == '.txt' and len(rel.parts) == 1:
            notes += 1
        else:
            raise ValueError(f'Unexpected file in replay folder: {rel}')
        name = 'Replays/' + rel.as_posix()
        require(name.casefold() not in names, f'Duplicate replay filename: {name}')
        names.add(name.casefold())
        files[name] = path
    require(tracks and notes <= 1, 'Expected replay files and at most one root text file')
    print(f"Replays · {tracks} recordings, {notes} readme")
    return files


def build_zip(stage, dest, target, replays=None, shipping=False):
    filename = f"{LABEL}-{target}.zip"
    final = dest / filename
    tmp = final.with_suffix('.zip.tmp')
    with ZipFile(tmp, 'w') as out:
        if target=='Source':
            add_source(out)
        else:
            folder = LABEL+'/'
            if target == 'macOS-universal':
                with ZipFile(stage/'macOS/AbyssalKitchen.zip') as mac:
                    for z in mac.infolist():
                        if not z.is_dir():
                            put(out,folder+z.filename,mac.read(z),bool(z.external_attr>>16 & 0o111))
            elif target == 'Linux-x64':
                put(out, folder+'AbyssalKitchen.x86_64', (stage/'Linux/AbyssalKitchen.x86_64').read_bytes(), True)
                for so in ('libabyssal_steam.linux.x86_64.so', 'libsteam_api.so'):
                    put(out, folder+so, (stage/'Linux'/so).read_bytes(), True)
            elif target == 'Windows-x64':
                for name in ('AbyssalKitchen.exe', 'AbyssalKitchen.pck',
                             'abyssal_steam.windows.x86_64.dll', 'steam_api64.dll'):
                    put(out, folder+name, (stage/'Windows'/name).read_bytes())
            else:
                raise ValueError(target)
            if not shipping:
                note_path = 'docs/体验说明.txt' if LABEL.endswith('-Review') else 'docs/试玩说明.txt'
                note = (ROOT/note_path).read_text(encoding='utf-8').replace('\n','\r\n')
                put(out,folder+'试玩说明.txt',note.encode('utf-8-sig'))
            legal = sorted((ROOT/'game/assets/legal').glob('*.txt'))
            require({'Godot.txt', 'Apache-2.0.txt', 'Noto-OFL.txt', 'ArkPixel-OFL.txt', 'Voices.txt'}
                    <= {p.name for p in legal if p.stat().st_size}, 'Incomplete license notices')
            for f in legal:
                put(out,folder+'Licenses/'+f.name,f.read_bytes())
            if not shipping:
                for name, path in (replays or {}).items():
                    put(out, folder+name, path.read_bytes())
    with ZipFile(tmp) as archive:
        require(archive.testzip() is None, f"CRC check failed on {filename}")
        if target=='Linux-x64':
            require(archive.getinfo(LABEL+'/AbyssalKitchen.x86_64').external_attr>>16 & 0o111, 'Not executable')
        if shipping:
            names = archive.namelist()
            require(not any('Replays/' in n or n.endswith('.akrep') or n.endswith('steam_appid.txt') for n in names),
                    f'Shipping archive leaked dev/replay files: {names}')
    tmp.replace(final)
    print(f"OK    {filename}    {final.stat().st_size:,} bytes", flush=True)


def sums(dest):
    with (dest/'SHA256SUMS.txt').open('w',encoding='ascii',newline='\n') as out:
        for f in sorted(dest.glob(LABEL+'-*.zip')):
            out.write(f"{hashlib.sha256(f.read_bytes()).hexdigest()}  {f.name}\n")


if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('--stage',type=Path,default=ROOT/'build')
    args.add_argument('--out',type=Path,default=ROOT/'artifacts')
    args.add_argument('--only',choices=('desktop','source'))
    args.add_argument('--platform',nargs='+',choices=PLATFORMS,default=PLATFORMS)
    args.add_argument('--replay',type=Path,help='Copy .akrep files and an optional readme to Replays/ beside the game')
    args.add_argument('--review',action='store_true')
    args.add_argument('--shipping',action='store_true',help='Verify and package a store shipping build (zero replay code/files)')
    opts=args.parse_args()
    if opts.review and opts.shipping:
        args.error('--review and --shipping cannot be combined')
    if opts.shipping:
        if opts.replay:
            args.error('--replay is forbidden in --shipping builds')
        LABEL += '-Shipping'
        opts.only = 'desktop'
    elif opts.review:
        LABEL += '-Review'
        opts.only='desktop'
    opts.out.mkdir(exist_ok=True,parents=True)
    if opts.replay and opts.only=='source':
        args.error('--replay requires desktop packaging')
    if opts.only!='source':
        selected = tuple(dict.fromkeys(opts.platform))
        tracks = {} if opts.shipping else replay_files(opts.replay)
        check_exports(opts.stage,opts.review,selected,opts.shipping)
        for platform in selected:
            build_zip(opts.stage,opts.out,SUFFIXES[platform],tracks,opts.shipping)
    if opts.only!='desktop':
        build_zip(opts.stage,opts.out,'Source')
    sums(opts.out)
