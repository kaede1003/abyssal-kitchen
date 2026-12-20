"""Compare tracked PNG pixels, independent of metadata and filter settings.

Run from a full checkout with git history, Pillow and numpy. No source
images are written. The alpha union excludes hidden RGB in transparent
padding. "Visible" here means at least one nonzero alpha, not perception.
"""
import argparse
import csv
import io
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def pixels(ref, path):
    blob = git("show", ref + ":" + path)
    with Image.open(io.BytesIO(blob)) as im:
        return np.asarray(im.convert("RGBA")), len(blob)


def compare(old, new):
    delta = git("diff", "--no-renames", "--name-status", "-z", old, new, "--", "*.png")
    items = iter(delta.decode().rstrip("\0").split("\0"))
    for status, path in zip(items, items):
        if status == "D":
            raise ValueError(f"Removed artwork requires manual review: {path}")
        current, size = pixels(new, path)
        h, w = current.shape[:2]
        row = [path, status, w, h, size]
        if status == "A":
            yield row + ["", "", "", "", ""]
            continue
        previous, was = pixels(old, path)
        if previous.shape != current.shape:
            yield row + [was, "changed", "", "", ""]
            continue
        visible = (current[:, :, 3] > 0) | (previous[:, :, 3] > 0)
        rgb = np.abs(previous[:, :, :3].astype(np.int16) - current[:, :, :3])
        count = max(1, int(visible.sum()))
        changed = (visible & (rgb.max(axis=2) != 0)).sum() / count
        mean = (rgb.sum(axis=2) * visible).sum() / (3 * count)
        alpha = int((previous[:, :, 3] != current[:, :, 3]).sum())
        yield row + [was, "same", round(100 * changed, 4), round(mean, 4), alpha]


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("base")
    cli.add_argument("revision")
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    with args.output.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["路径", "改动", "宽", "高", "文件字节", "原字节", "画布尺寸",
                         "可见区RGB变动百分比", "平均单色通道差", "透明度变化像素数"])
        writer.writerows(compare(args.base, args.revision))
