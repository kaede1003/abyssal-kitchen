"""Build offline desktop archives with notices, verify them, and write SHA-256 hashes."""
from __future__ import annotations

import argparse
import hashlib
import os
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
CERT_FILENAME = 'PrimoraStudio-CodeSign.cer'
CERT_INSTALLER_FILENAME = 'Install-PrimoraStudio-Cert.cmd'
CERT_README_FILENAME = 'Windows-CodeSign-README.txt'


def find_windows_public_cert(stage: Path) -> Path | None:
    """Locate the public X.509 PEM certificate (never any private key material)."""
    sign_dir = Path(os.environ.get('WIN_SIGN_DIR', str(Path.home() / '.config/abyssal-kitchen/signing')))
    candidates = [
        stage / 'Windows' / CERT_FILENAME,
        sign_dir / 'primora_codesign.cer',
        sign_dir / 'primora_codesign.crt',
    ]
    for path in candidates:
        if path.is_file() and path.stat().st_size > 0:
            raw = path.read_bytes()
            require(b'PRIVATE KEY' not in raw, f'Refusing to package private key material from {path}')
            if b'-----BEGIN CERTIFICATE-----' in raw:
                return path
    return None


def windows_cert_installer_cmd() -> bytes:
    """Generate a self-elevating Windows CMD script that trusts the DEV cert and clears SmartScreen MOTW."""
    lines = [
        '@echo off',
        'chcp 65001 >nul',
        'setlocal',
        'title Primora Studio - Abyssal Kitchen Code Signing Certificate Installer',
        '',
        'set "SELF_PATH=%~f0"',
        'set "SCRIPT_DIR=%~dp0"',
        'set "CERT_FILE=%SCRIPT_DIR%PrimoraStudio-CodeSign.cer"',
        'set "EXE_FILE=%SCRIPT_DIR%AbyssalKitchen.exe"',
        '',
        'net session >nul 2>&1',
        'if %errorlevel% neq 0 (',
        '    echo [Primora Studio] Requesting Administrator privileges ^(UAC^) / 正在请求管理员权限...',
        '    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:SELF_PATH -Verb RunAs"',
        '    exit /b',
        ')',
        '',
        'echo ========================================================================',
        'echo   Primora Studio - Abyssal Kitchen DEV Code Signing Setup',
        'echo   深渊厨房 Windows DEV 签名证书一键信任与 SmartScreen 解除脚本',
        'echo ========================================================================',
        'echo.',
        '',
        'if not exist "%CERT_FILE%" (',
        '    echo [ERROR] Public certificate not found: "%CERT_FILE%"',
        '    echo [错误] 未找到公钥证书文件: "%CERT_FILE%"',
        '    echo.',
        '    pause',
        '    exit /b 1',
        ')',
        '',
        'echo [1/3] Importing PrimoraStudio-CodeSign.cer into LocalMachine\\Root ...',
        'echo       正在导入至受信任的根证书颁发机构 ^(LocalMachine\\Root^)...',
        'certutil -addstore -f Root "%CERT_FILE%"',
        'if %errorlevel% neq 0 (',
        '    echo [ERROR] certutil failed importing into LocalMachine\\Root.',
        '    echo [错误] 导入 LocalMachine\\Root 失败，请确认已以管理员身份运行。',
        '    pause',
        '    exit /b 1',
        ')',
        'echo.',
        '',
        'echo [2/3] Importing PrimoraStudio-CodeSign.cer into LocalMachine\\TrustedPublisher ...',
        'echo       正在导入至受信任的发布者 ^(LocalMachine\\TrustedPublisher^)...',
        'certutil -addstore -f TrustedPublisher "%CERT_FILE%"',
        'if %errorlevel% neq 0 (',
        '    echo [ERROR] certutil failed importing into LocalMachine\\TrustedPublisher.',
        '    echo [错误] 导入 LocalMachine\\TrustedPublisher 失败。',
        '    pause',
        '    exit /b 1',
        ')',
        'echo.',
        '',
        'echo [3/3] Clearing Windows Mark-of-the-Web ^(Zone.Identifier^) via Unblock-File ...',
        'echo       正在清除从网络下载文件的 SmartScreen 拦截标记...',
        'if exist "%EXE_FILE%" (',
        '    powershell -NoProfile -ExecutionPolicy Bypass -Command "Unblock-File -LiteralPath $env:EXE_FILE -ErrorAction SilentlyContinue"',
        ')',
        'powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-ChildItem -LiteralPath $env:SCRIPT_DIR -Filter \'*.dll\' -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue"',
        'echo.',
        '',
        'if exist "%EXE_FILE%" (',
        '    echo [Verify] Authenticode signature status / 数字签名验证结果:',
        '    powershell -NoProfile -ExecutionPolicy Bypass -Command "$s = Get-AuthenticodeSignature -LiteralPath $env:EXE_FILE; Write-Host (\'  Status : \' + $s.Status); if ($s.SignerCertificate) { Write-Host (\'  Signer : \' + $s.SignerCertificate.Subject) }; if ($s.TimeStamperCertificate) { Write-Host (\'  TSA    : \' + $s.TimeStamperCertificate.Subject) }"',
        '    echo.',
        ')',
        '',
        'echo ========================================================================',
        'echo   [OK] Certificate installed ^& AbyssalKitchen.exe unblocked!',
        'echo   [完成] Primora Studio DEV 证书已信任，后续 DEV 版本可直接双击运行！',
        'echo ========================================================================',
        'echo.',
        'pause',
        'exit /b 0',
        '',
    ]
    # Windows cmd.exe fails on UTF-8 BOM, so emit UTF-8 without BOM + CRLF.
    return '\r\n'.join(lines).encode('utf-8')


def windows_codesign_readme() -> bytes:
    """Generate concise bilingual explanation of Authenticode signing & SmartScreen handling."""
    text = """Abyssal Kitchen — Windows 数字签名与 SmartScreen 说明 / Windows Code Signing Guide
========================================================================

1. 数字签名校验 / Verifying the Authenticode Signature
------------------------------------------------------------------------
- AbyssalKitchen.exe 已使用真实 SHA-256 Authenticode 数字签名，并附带
  DigiCert RFC 3161 可信时间戳。
- 可在 Windows 资源管理器中验证：右键点击 AbyssalKitchen.exe -> 属性 ->
  数字签名（Signer: Primora Studio）。

- AbyssalKitchen.exe carries a real SHA-256 Authenticode signature with a
  DigiCert RFC 3161 timestamp.
- Verify in File Explorer: Right-click AbyssalKitchen.exe -> Properties ->
  Digital Signatures (Signer: Primora Studio).

2. 为什么首次运行会出现 SmartScreen 提示及一键解决方法 / Why SmartScreen Warns on DEV Builds
------------------------------------------------------------------------
- 当前测试/开发版（DEV）使用 Primora Studio 内部自签名开发证书进行签名，
  新电脑上的 Windows Defender SmartScreen 默认不会信任未登记的内部证书，
  因此首次双击时可能弹出蓝屏拦截警告。
- 在当前测试电脑上，只需以普通方式双击一次同目录中的：
      Install-PrimoraStudio-Cert.cmd
  脚本会自动请求管理员权限（UAC），将公开证书 PrimoraStudio-CodeSign.cer
  导入本机 LocalMachine\\Root 与 LocalMachine\\TrustedPublisher，并对
  AbyssalKitchen.exe 执行 Unblock-File 清除下载来源标记（Zone.Identifier）。
- 信任一次后，本机运行所有 Primora Studio DEV 测试版均不再弹出 SmartScreen 警告。

- DEV builds are signed with Primora Studio's internal self-signed DEV certificate.
  Windows Defender SmartScreen warns on fresh machines until that public certificate
  is trusted locally.
- Run Install-PrimoraStudio-Cert.cmd once on your Windows test PC. It requests UAC
  elevation, imports PrimoraStudio-CodeSign.cer into LocalMachine\\Root and
  LocalMachine\\TrustedPublisher, and runs Unblock-File on AbyssalKitchen.exe to
  clear the Mark-of-the-Web (Zone.Identifier).

3. 公开发布 / 商业分发零警告配置 / Commercial Distribution (Zero SmartScreen)
------------------------------------------------------------------------
- 面向公网玩家正式发布、需要在任意全新 Windows 电脑零警告启动时，请使用
  商业 EV 代码签名证书（EV Code Signing）或 Microsoft Azure Trusted Signing：
  在执行 `tools/export.sh Windows` 前设置环境变量：
      export WIN_SIGN_PFX=/path/to/commercial-ev-cert.pfx
      export WIN_SIGN_PASS="your-pfx-password"
      tools/export.sh --shipping Windows
"""
    return text.replace('\n', '\r\n').encode('utf-8-sig')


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


def project_version():
    project = (ROOT / 'project.godot').read_text(encoding='utf-8')
    match = re.search(r'^config/version="([^"]+)"', project, re.MULTILINE)
    require(match, 'Expected config/version in project.godot')
    return match.group(1)


def build_zip(stage, dest, target, replays=None, shipping=False, demo=False):
    store_build = shipping or demo
    filename = f"{LABEL}-{target}.zip"
    final = dest / filename
    tmp = final.with_suffix('.zip.tmp')
    bundled_win_cert = False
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
                cer_path = find_windows_public_cert(stage)
                if cer_path is not None and not (store_build and os.environ.get('WIN_SIGN_PFX')):
                    put(out, folder+CERT_FILENAME, cer_path.read_bytes())
                    put(out, folder+CERT_INSTALLER_FILENAME, windows_cert_installer_cmd())
                    put(out, folder+CERT_README_FILENAME, windows_codesign_readme())
                    bundled_win_cert = True
            else:
                raise ValueError(target)
            if demo:
                note = (ROOT / 'docs/试玩版说明.txt').read_text(encoding='utf-8').replace('\n', '\r\n')
                put(out, folder + '试玩版说明.txt', note.encode('utf-8-sig'))
            elif not shipping:
                note_path = 'docs/体验说明.txt' if LABEL.endswith('-Review') else 'docs/试玩说明.txt'
                note = (ROOT/note_path).read_text(encoding='utf-8').replace('\n','\r\n')
                put(out,folder+'试玩说明.txt',note.encode('utf-8-sig'))
            legal = sorted((ROOT/'game/assets/legal').glob('*.txt'))
            require({'Godot.txt', 'Apache-2.0.txt', 'Noto-OFL.txt', 'ArkPixel-OFL.txt', 'Voices.txt'}
                    <= {p.name for p in legal if p.stat().st_size}, 'Incomplete license notices')
            for f in legal:
                put(out,folder+'Licenses/'+f.name,f.read_bytes())
            if not store_build:
                for name, path in (replays or {}).items():
                    put(out, folder+name, path.read_bytes())
    with ZipFile(tmp) as archive:
        require(archive.testzip() is None, f"CRC check failed on {filename}")
        names = archive.namelist()
        require(not any(n.lower().endswith(('.key', '.pfx', '.p12', '.pass')) for n in names),
                f'Private signing material leaked into archive: {names}')
        if target=='Linux-x64':
            require(archive.getinfo(LABEL+'/AbyssalKitchen.x86_64').external_attr>>16 & 0o111, 'Not executable')
        if bundled_win_cert:
            for req_name in (CERT_FILENAME, CERT_INSTALLER_FILENAME, CERT_README_FILENAME):
                require(LABEL+'/'+req_name in names, f'Missing Windows signing helper in zip: {req_name}')
            require(b'PRIVATE KEY' not in archive.read(LABEL+'/'+CERT_FILENAME),
                    'Private key leaked into packaged PrimoraStudio-CodeSign.cer')
        if store_build:
            require(not any('Replays/' in n or n.endswith('.akrep') or n.endswith('steam_appid.txt') for n in names),
                    f'Store/Demo archive leaked dev/replay files: {names}')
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
    args.add_argument('--demo',action='store_true',help='Verify and package a commercial S1-S2 Demo build (zero replay code/files)')
    opts=args.parse_args()
    if sum(bool(x) for x in (opts.review, opts.shipping, opts.demo)) > 1:
        args.error('--review, --shipping, and --demo are mutually exclusive')
    if opts.demo:
        if opts.replay:
            args.error('--replay is forbidden in --demo builds')
        LABEL = f'AbyssalKitchen-Demo-v{project_version()}'
        opts.only = 'desktop'
    elif opts.shipping:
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
        tracks = {} if (opts.shipping or opts.demo) else replay_files(opts.replay)
        check_exports(opts.stage,opts.review,selected,opts.shipping,opts.demo)
        for platform in selected:
            build_zip(opts.stage,opts.out,SUFFIXES[platform],tracks,opts.shipping,opts.demo)
    if opts.only!='desktop':
        build_zip(opts.stage,opts.out,'Source')
    sums(opts.out)
