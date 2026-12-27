#!/usr/bin/env python3
"""Strip all replay code, replay assets, and dev-only metadata from an export snapshot.

Usage:
    python3 tools/strip_shipping.py <snapshot_dir>

Operates strictly on a temporary export snapshot (never on the git working tree).
"""
from __future__ import annotations

import json
import re
import shutil
import sys
from pathlib import Path

REPLAY_I18N_WORDS = (
    'replay',
    'akrep',
    '录像',
    '回放',
    '录制',
    '放映',
    '片名',
    '重播',
    '录制时的游戏版本',
)

FORBIDDEN_CODE_TOKENS = (
    'game/replay',
    'replay_sink',
    'replay_playing',
    'present_replay',
    'open_library',
    'dive_track',
    'story_track',
    'deck.gd',
    'akrep',
    'AKREPLAY',
    'AKREPEND',
    '--verify-replay',
    '--replay=',
    'DEV_REPLAY',
    '录像舱',
    '录制与回放',
)


def strip_gd_file(path: Path) -> bool:
    original = path.read_text(encoding='utf-8')
    lines = original.splitlines(keepends=True)
    out: list[str] = []
    state = 'normal'  # normal | skip | else

    for lineno, line in enumerate(lines, 1):
        stripped = line.strip()
        if stripped == '# DEV_REPLAY_BEGIN':
            if state != 'normal':
                raise ValueError(f'{path}:{lineno}: nested or unexpected DEV_REPLAY_BEGIN')
            state = 'skip'
            continue
        if stripped == '# DEV_REPLAY_ELSE':
            if state != 'skip':
                raise ValueError(f'{path}:{lineno}: unexpected DEV_REPLAY_ELSE')
            state = 'else'
            continue
        if stripped == '# DEV_REPLAY_END':
            if state not in ('skip', 'else'):
                raise ValueError(f'{path}:{lineno}: unexpected DEV_REPLAY_END')
            state = 'normal'
            continue

        if state == 'skip':
            continue
        if state == 'else':
            # Uncomment "# <code>" while preserving leading tabs/spaces.
            match = re.match(r'^([ \t]*)# ?(.*)$', line.rstrip('\r\n'))
            if not match:
                raise ValueError(f'{path}:{lineno}: expected commented fallback line inside DEV_REPLAY_ELSE')
            eol = '\r\n' if line.endswith('\r\n') else ('\n' if line.endswith('\n') else '')
            indent, body = match.group(1), match.group(2)
            out.append((indent + body + eol) if body else eol)
            continue

        # Single-line DEV_REPLAY removal.
        if re.search(r'#\s*DEV_REPLAY\b', line):
            continue

        out.append(line)

    if state != 'normal':
        raise ValueError(f'{path}: unclosed DEV_REPLAY_BEGIN block')

    updated = ''.join(out)
    if updated != original:
        path.write_text(updated, encoding='utf-8')
        return True
    return False


def strip_shell_i18n(path: Path) -> int:
    table = json.loads(path.read_text(encoding='utf-8'))
    kept: dict[str, list[str]] = {}
    removed = 0
    for key, row in table.items():
        blob = (key + ' ' + ' '.join(row)).lower()
        if any(word in blob for word in REPLAY_I18N_WORDS):
            removed += 1
            continue
        if not (isinstance(row, list) and len(row) == 9 and all(isinstance(v, str) and v.strip() for v in row)):
            raise ValueError(f'{path}: malformed i18n row for key {key!r}')
        kept[key] = row
    path.write_text(json.dumps(kept, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    return removed


def strip_code_comments(gd_source: str) -> str:
    """Remove GDScript line comments outside string literals for strict code auditing."""
    out: list[str] = []
    for line in gd_source.splitlines():
        in_str = ''
        escaped = False
        buf: list[str] = []
        for ch in line:
            if in_str:
                buf.append(ch)
                if escaped:
                    escaped = False
                elif ch == '\\':
                    escaped = True
                elif ch == in_str:
                    in_str = ''
            else:
                if ch in ('"', "'"):
                    in_str = ch
                    buf.append(ch)
                elif ch == '#':
                    break
                else:
                    buf.append(ch)
        out.append(''.join(buf))
    return '\n'.join(out)


def audit_snapshot(root: Path, expected_mode: str = 'shipping') -> None:
    game_dir = root / 'game'
    if (game_dir / 'replay').exists():
        raise ValueError(f'{expected_mode} audit failed: game/replay directory still exists')
    if (game_dir / 'i18n/reels.json').exists():
        raise ValueError(f'{expected_mode} audit failed: game/i18n/reels.json still exists')
    if (root / 'steam_appid.txt').exists():
        raise ValueError(f'{expected_mode} audit failed: steam_appid.txt must not ship')

    cfg_path = game_dir / 'steam/steam_config.json'
    cfg = json.loads(cfg_path.read_text(encoding='utf-8'))
    if cfg.get('build_mode') != expected_mode:
        raise ValueError(f'{expected_mode} audit failed: steam_config.json build_mode={cfg.get("build_mode")!r}')

    proj_text = (root / 'project.godot').read_text(encoding='utf-8')
    if 'config/custom_user_dir_name="AbyssalKitchenTides"' not in proj_text:
        raise ValueError(f'{expected_mode} audit failed: custom_user_dir_name must stay AbyssalKitchenTides for save transfer')

    hits: list[str] = []
    for path in sorted(game_dir.rglob('*')):
        if not path.is_file():
            continue
        if path.suffix == '.gd':
            code = strip_code_comments(path.read_text(encoding='utf-8'))
            for token in FORBIDDEN_CODE_TOKENS:
                if token in code:
                    hits.append(f'{path.relative_to(root)}: {token!r}')
        elif path.suffix == '.json':
            raw = path.read_text(encoding='utf-8')
            for token in FORBIDDEN_CODE_TOKENS:
                if token in raw:
                    hits.append(f'{path.relative_to(root)}: {token!r}')
    if hits:
        raise ValueError(f'{expected_mode} audit failed — residual replay references:\n  ' + '\n  '.join(hits))


def configure_demo_snapshot(root: Path) -> None:
    """Configure Demo display metadata & feature tag without touching user save directory."""
    proj_path = root / 'project.godot'
    proj_text = proj_path.read_text(encoding='utf-8')
    proj_updated, count = re.subn(
        r'^config/name="[^"]*"$',
        'config/name="深渊厨房：地心美食 Demo"',
        proj_text,
        count=1,
        flags=re.MULTILINE,
    )
    if count != 1:
        raise ValueError('Demo configure failed: could not update config/name in project.godot')
    if 'config/custom_user_dir_name="AbyssalKitchenTides"' not in proj_updated:
        raise ValueError('Demo configure failed: custom_user_dir_name missing or altered')
    proj_path.write_text(proj_updated, encoding='utf-8')

    presets_path = root / 'export_presets.cfg'
    if presets_path.is_file():
        presets = presets_path.read_text(encoding='utf-8')
        presets = re.sub(
            r'^custom_features="([^"]*)"$',
            lambda m: 'custom_features="demo"' if not m.group(1) else (
                m.group(0) if 'demo' in m.group(1).split(',') else f'custom_features="{m.group(1)},demo"'
            ),
            presets,
            flags=re.MULTILINE,
        )
        presets = re.sub(
            r'^application/product_name="[^"]*"$',
            'application/product_name="Abyssal Kitchen Demo"',
            presets,
            flags=re.MULTILINE,
        )
        presets = re.sub(
            r'^application/file_description="[^"]*"$',
            'application/file_description="Abyssal Kitchen Demo"',
            presets,
            flags=re.MULTILINE,
        )
        presets_path.write_text(presets, encoding='utf-8')


def strip_shipping(root: Path, demo: bool = False) -> None:
    root = root.resolve()
    if (root / '.git').exists():
        raise ValueError(f'Refusing to strip a git repository directly: {root}')
    game_dir = root / 'game'
    if not (root / 'project.godot').is_file() or not game_dir.is_dir():
        raise ValueError(f'Invalid Godot snapshot directory: {root}')

    mode = 'demo' if demo else 'shipping'

    # 1. Remove replay subsystem, replay localization table, internal README, and dev appid file.
    replay_dir = game_dir / 'replay'
    if replay_dir.exists():
        shutil.rmtree(replay_dir)
    for drop in (
        game_dir / 'i18n/reels.json',
        game_dir / 'food/README.md',
        root / 'steam_appid.txt',
    ):
        if drop.exists():
            drop.unlink()

    # 2. Strip replay strings from shell.json.
    shell_path = game_dir / 'i18n/shell.json'
    removed_keys = strip_shell_i18n(shell_path) if shell_path.is_file() else 0

    # 3. Strip DEV_REPLAY lines/blocks from every GDScript file.
    modified_scripts = 0
    for gd_path in sorted(game_dir.rglob('*.gd')):
        if strip_gd_file(gd_path):
            modified_scripts += 1

    # 4. Switch Steam configuration to shipping or demo build mode.
    cfg_path = game_dir / 'steam/steam_config.json'
    cfg = json.loads(cfg_path.read_text(encoding='utf-8'))
    cfg['build_mode'] = mode
    cfg_path.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

    # 5. For commercial Demo builds, inject demo feature flag & display names while keeping AbyssalKitchenTides.
    if demo:
        configure_demo_snapshot(root)

    # 6. Strictly audit the resulting snapshot.
    audit_snapshot(root, expected_mode=mode)
    tag = 'Demo' if demo else 'Shipping'
    print(
        f'{tag} strip OK · removed game/replay + reels.json, '
        f'stripped {modified_scripts} scripts, removed {removed_keys} shell i18n keys, '
        f'build_mode={mode}, 0 replay references remaining'
    )


if __name__ == '__main__':
    args = sys.argv[1:]
    demo_flag = False
    if '--demo' in args:
        demo_flag = True
        args = [a for a in args if a != '--demo']
    if len(args) != 1:
        sys.stderr.write('Usage: python3 tools/strip_shipping.py [--demo] <snapshot_dir>\n')
        sys.exit(2)
    strip_shipping(Path(args[0]), demo=demo_flag)
