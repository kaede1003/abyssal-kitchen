#!/usr/bin/env python3
"""Run Linux release replays in clean profiles, failing on the first engine error.

python3 tools/verify_replays.py build/Linux/AbyssalKitchen.x86_64 Replays/
python3 tools/verify_replays.py ./AbyssalKitchen.x86_64 route.akrep --chapter 3 --timeout 300
"""
import argparse
import codecs
import math
import os
from pathlib import Path
import signal
import subprocess
import sys
from tempfile import TemporaryDirectory
import time


def stop(process):
    # Stop the whole session even if invoked through a launcher.
    if process.poll() is not None:
        return
    try:
        os.killpg(process.pid, signal.SIGTERM)
        try:
            process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGKILL)
            process.wait()
    except ProcessLookupError:
        process.wait()


def run(binary, replay, chapter, timeout):
    cmd = [str(binary), '--headless', '--fixed-fps', '60', '--audio-driver', 'Dummy',
           '--', f'--replay={replay}', f'--chapter={chapter}', '--quit-after-replay', '--verify-replay']
    print(f'Verifying {replay} from chapter {chapter}', flush=True)
    start = time.monotonic()
    with TemporaryDirectory(prefix='ak-replay-') as directory:
        home = Path(directory)
        env = dict(os.environ, HOME=directory)
        for name in ('DATA_HOME', 'CONFIG_HOME', 'CACHE_HOME', 'STATE_HOME', 'RUNTIME_DIR'):
            folder = home / name.lower()
            folder.mkdir(mode=0o700)
            env['XDG_' + name] = str(folder)
        # Use two independent file offsets. readline() on a pipe could block
        # forever if compilation fails before a newline or the game loop starts.
        log = home / 'engine.log'
        complete = False
        failure = ''
        decoder = codecs.getincrementaldecoder('utf-8')(errors='replace')
        tail = b'\n'
        with log.open('wb') as writer, log.open('rb') as reader:
            process = subprocess.Popen(cmd, env=env, cwd=home, stdout=writer,
                                       stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
                                       start_new_session=True)
            try:
                while True:
                    code = process.poll()
                    chunk = reader.read(65536)
                    if chunk:
                        print(decoder.decode(chunk), end='', flush=True)
                        window = tail + chunk
                        if b'SCRIPT ERROR' in window or b'ERROR:' in window:
                            failure = 'Godot reported an error'
                            break
                        # A chapter title in a PLAY line is not a completion marker.
                        complete |= b'\nREPLAY COMPLETE' in window
                        tail = window[-16:]
                    elif code is not None:
                        if code:
                            failure = f'Godot exited with status {code}'
                        elif not complete:
                            failure = 'missing REPLAY COMPLETE'
                        break
                    if time.monotonic() - start >= timeout:
                        failure = f'timed out after {timeout:g}s'
                        break
                    if not chunk:
                        time.sleep(.1)
            finally:
                stop(process)
                print(decoder.decode(reader.read(65536), final=True), end='', flush=True)
    if failure:
        raise RuntimeError(f'{replay.name}: {failure}')
    print(f'PASS {replay.name} ({time.monotonic() - start:.1f}s)', flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('binary', type=Path, help='Linux export executable')
    parser.add_argument('replays', type=Path, help='.akrep file or directory to scan recursively')
    parser.add_argument('--chapter', type=int, default=1, help='1-based starting chapter for a single file')
    parser.add_argument('--timeout', type=float, default=1800, help='seconds per replay (default 1800)')
    args = parser.parse_args()
    binary = args.binary.resolve()
    source = args.replays.resolve()
    if not binary.is_file() or not os.access(binary, os.X_OK):
        parser.error(f'Not an executable file: {binary}')
    if args.chapter < 1 or (source.is_dir() and args.chapter != 1):
        parser.error('Use chapter 1 for directories, or a positive chapter for a single file')
    if not math.isfinite(args.timeout) or args.timeout <= 0:
        parser.error('--timeout must be a positive finite number')
    if source.is_dir():
        files = sorted(p for p in source.rglob('*') if p.is_file() and p.suffix.lower() == '.akrep')
    else:
        files = [source] if source.is_file() and source.suffix.lower() == '.akrep' else []
    if not files:
        parser.error(f'No replay files found: {source}')
    try:
        for replay in files:
            run(binary, replay, args.chapter, args.timeout)
    except (OSError, RuntimeError) as exc:
        print(f'FAIL {exc}', file=sys.stderr)
        return 1
    print(f'PASS {len(files)} replay(s)')
    return 0


if __name__ == '__main__':
    sys.exit(main())
