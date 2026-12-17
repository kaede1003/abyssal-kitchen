"""Build offline desktop archives with notices, verify them, and write SHA-256 hashes."""
from __future__ import annotations

import argparse
import hashlib
import stat
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
from check_exports import ROOT, check_exports, require

LABEL = 'AbyssalKitchen-M1'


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
    for folder in ('game','docs','tests','tools','extensions'):
        files.extend(p for p in (ROOT / folder).rglob('*') if include(p))
    for path in sorted(files):
        put(archive, LABEL+'/'+path.relative_to(ROOT).as_posix(),path.read_bytes(),path.suffix=='.sh')
    require(LABEL+'/game/main.tscn' in archive.namelist(), 'Source missing main scene')


def build_zip(stage, dest, target):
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
            elif target == 'Windows-x64':
                for ext in ['exe','pck']:
                    name = 'AbyssalKitchen.'+ext
                    put(out,folder+name,(stage/'Windows'/name).read_bytes())
            else:
                raise ValueError(target)
            note_path = 'docs/体验说明.txt' if LABEL.endswith('-Review') else 'docs/试玩说明.txt'
            note = (ROOT/note_path).read_text(encoding='utf-8').replace('\n','\r\n')
            put(out,folder+'试玩说明.txt',note.encode('utf-8-sig'))
            for f in sorted((ROOT/'game/assets/legal').glob('*.txt')):
                put(out,folder+'Licenses/'+f.name,f.read_bytes())
    with ZipFile(tmp) as archive:
        require(archive.testzip() is None, f"CRC check failed on {filename}")
        if target=='Linux-x64':
            require(archive.getinfo(LABEL+'/AbyssalKitchen.x86_64').external_attr>>16 & 0o111, 'Not executable')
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
    args.add_argument('--review',action='store_true')
    opts=args.parse_args()
    if opts.review:
        LABEL = 'AbyssalKitchen-Review'
        opts.only='desktop'
    opts.out.mkdir(exist_ok=True,parents=True)
    if opts.only!='source':
        check_exports(opts.stage,opts.review)
        for platform in ('Windows-x64','Linux-x64','macOS-universal'):
            build_zip(opts.stage,opts.out,platform)
    if opts.only!='desktop':
        build_zip(opts.stage,opts.out,'Source')
    sums(opts.out)
