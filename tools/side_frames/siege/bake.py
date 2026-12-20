"""Bake or verify from the repo with Python 3.11 and Pillow 12.2.0.
python tools/side_frames/siege/bake.py [--check]
"""
from pathlib import Path
import sys

from PIL import Image

import prawn
import citadel

OUT = Path(__file__).resolve().parents[3] / "game/art/side/siege"
VERIFY = "--check" in sys.argv
COLUMNS = 12


def sheet(name, count, size, paint):
    w, h = (n*3 for n in size)
    canvas = Image.new("RGBA", (w*COLUMNS, h*(count//COLUMNS)))
    markers = []
    seen = set()
    for i in range(count):
        cell, joints = paint(i)
        x0,y0,x1,y1 = cell.getbbox()
        assert min(x0,y0,w-x1,h-y1) >= 3, (name, i, cell.getbbox())
        canvas.paste(cell, (w*(i%COLUMNS),h*(i//COLUMNS)))
        seen.add(hash(cell.tobytes()))
        markers.append("\t"+str(joints)+",")
    path = OUT/(name+".png")
    assert len(seen) >= count*.95
    if VERIFY:
        assert Image.open(path).tobytes() == canvas.tobytes(), name
    else:
        canvas.save(path)
    print(name, canvas.size, len(seen), "distinct silhouettes and colours from", count, "poses")
    return "const " + name.upper() + ":=[\n" + "\n".join(markers) + "\n]\n"


if __name__ == "__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    report = "extends RefCounted\n## Generated with tools/side_frames/siege/bake.py. World pixel offsets.\n"
    report += "## Hammer tips and sail base, relative to the head.\n"
    n = sum(prawn.COUNT)
    report += sheet("prawn", n*2, prawn.SIZE, lambda i:prawn.paint(i%n,i>=n))
    report += "## Thorax, shell, brow, wrist and tilt for the road legs, tower and coils.\n"
    report += sheet("citadel", len(citadel.MOVES)*citadel.COUNT, citadel.SIZE, citadel.paint)
    data = OUT/"siege_sockets.gd"
    if VERIFY:
        assert data.read_text(encoding="utf-8") == report
    else:
        data.write_text(report, encoding="utf-8", newline="\n")
