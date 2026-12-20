"""Build an offline comparison from actual Godot tile grids.

godot --headless --script tests/karst.gd -- --proof="$PWD/artifacts/karst"
python3 tools/review/karst.py artifacts/karst artifacts/Karst.html
"""
import argparse
import json
from pathlib import Path


# Keep unknown tiles visible as bare rock, rather than inferring an empty
# passage. Sites are physical tiles. Empty spaces in their rooms stay empty.
KEYS = "air water swamp lava rock bedrock gate site ore stone crystal chip relic cap spice eel dense sand icicle spire".split()
CODES = {name: chr(65 + i) for i, name in enumerate(KEYS)}


def load(path):
    row = json.loads(path.read_text(encoding="utf8"))
    cells = row.pop("grid")
    if len(cells) != row["width"] * (row["depth"] + 1):
        raise ValueError("Truncated map " + path.name)
    row["data"] = "".join(CODES["site"] if tile.startswith("site_") else
                          CODES.get(tile, CODES["rock"]) for tile in cells)
    return row


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("input", type=Path)
    cli.add_argument("output", type=Path)
    opts = cli.parse_args()
    maps = []
    for path in sorted(opts.input.glob("*-karst.json")):
        fresh = load(path)
        old = load(path.with_name(path.name.replace("-karst.", "-legacy.")))
        if any(old[k] != fresh[k] for k in ("width", "depth", "seed", "story")):
            raise ValueError("Unmatched map pair " + path.name)
        maps.append((old, fresh))
    if not maps:
        raise ValueError("Run tests/karst.gd with --proof first")
    maps.sort(key=lambda pair: (not pair[1]["story"], pair[1]["relief"]))
    data = json.dumps(maps, separators=(",", ":")).replace("<", "\\u003c")
    template = Path(__file__).with_suffix(".html").read_text(encoding="utf8")
    opts.output.parent.mkdir(exist_ok=True, parents=True)
    opts.output.write_text(template.replace("__MAPS__", data), encoding="utf8")
    print("Verified", len(maps), "pairs ·", opts.output)


if __name__ == "__main__":
    main()
