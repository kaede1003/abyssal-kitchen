"""Attach the procedural source of each baked atlas. Preserve every image byte."""
from pathlib import Path
from struct import pack, unpack_from
from zlib import crc32

ROOT = Path(__file__).resolve().parents[1] / 'game/art/vista'
KEY = b"Source\x00"


def add_source(path: Path, description: str):
    original = path.read_bytes()
    if not original.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError(path)
    parts = [original[:8]]
    at = 8
    while at < len(original):
        size, typ = unpack_from(">I4s", original, at)
        chunk = original[at:at + size + 12]
        if len(chunk) != size + 12 or crc32(chunk[4:-4]) != unpack_from(">I", chunk, size + 8)[0]:
            raise ValueError(f"Invalid PNG chunk at {at} in {path.name}")
        at += len(chunk)
        if typ == b"tEXt" and chunk[8:].startswith(KEY):
            continue
        if typ == b"IEND":
            text = b"tEXt" + KEY + description.encode("ascii")
            parts.append(pack(">I", len(text)-4) + text + pack(">I", crc32(text)))
        parts.append(chunk)
    stamped = b"".join(parts)
    if stamped != original:
        path.write_bytes(stamped)
    print(path.name, description)


if __name__ == "__main__":
    for atlas in sorted(ROOT.glob('*.png')):
        if atlas.stem == "spacecraft":
            source = "tests/vista_ship.gd (folding hull, landing gear, dining room and dock, 1px HD refined)"
        elif atlas.stem in ("land0", "land1", "land2"):
            source = "tests/vista_sky.gd + tests/vista_terrain.gd (day and dusk, biome %s, 1px HD cliff strata)" % atlas.stem[-1]
        else:
            raise ValueError(f"Unattributed atlas: {atlas.name}")
        add_source(atlas, "Abyssal Kitchen. Original procedural pixel art. "
                          "godot --headless --script tests/vista_bake.gd. " + source)

    cast_root = Path(__file__).resolve().parents[1] / 'game/art/cast'
    cast_sources = {
        "diners_hd": "4x HD articulated pixel-art diner and staff rig atlas (game/art/cast/hd_layout.gd, game/art/cast_diners.gd)",
        "beasts_hd": "4x HD articulated pixel-art cave beast and boss rig atlas (game/art/cast/hd_layout.gd, game/art/cast_beasts.gd)",
        "icons_hd": "4x HD 48x48 pixel-art UI, dish, tool, and material icon atlas (game/art/cast/icons_layout.gd, game/art/cast.gd)",
    }
    for atlas in sorted(cast_root.glob('*.png')):
        if atlas.stem not in cast_sources:
            raise ValueError(f"Unattributed cast atlas: {atlas.name}")
        add_source(atlas, "Abyssal Kitchen. Original HD pixel art. " + cast_sources[atlas.stem])
