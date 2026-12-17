"""从空白画布生成地底矿床图集。

Python 3.12 与以下版本可重现项目内的文件。

    python3 -m pip install Pillow==13.0.0 numpy==2.3.5 scipy==1.17.0
    python3 tools/paint_outcrops.py --check
    python3 tools/paint_outcrops.py
    godot --headless --import

默认写入 game/art/strata/outcrops.png。传入其他路径可单独预览新图集。
使用 --check 只在内存中生成图集并逐字节比较，磁盘上的文件保持原样。

每种资源由细屑、碎块和大晶面三层组成。三层都能横纵循环，原生像素
尺寸与角色一致。游戏按世界坐标选择样本，邻接形状、勘察与开挖决定
每一层的可见度。改动图集排布时请同步 game/world/cavern_atlas.gd。
"""

from argparse import ArgumentParser
from io import BytesIO
from math import sin, cos, tau
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, maximum_filter

W, H, PAD = 400, 240, 40
OUTPUT = Path(__file__).resolve().parents[1] / "game" / "art" / "strata" / "outcrops.png"
# Ink, crevice, shade, reflected side, mid, crown, warm edge, specular.
SWATCHES = [
    "0b1120 16233a 2b3d54 415772 607892 869eae b5c7c9 e3eed6",
    "151626 2b1a27 513036 854739 bb6439 ec9149 f8c073 ffedb5",
    "0b0f28 171c4e 254989 2574bc 2b9bd5 5ecdf2 9af3ff f7ffdf",
    "091823 102d35 175044 247053 3f9868 6fcd94 9be4a3 fbec99",
    "170f21 3a1a2e 651f34 9e2c36 d83c31 f26939 ffa255 ffe4a0",
    "101628 162839 234763 386589 568aa0 90b7b8 d5d8ab f2db83",
    "111426 1e213b 144250 176061 239082 4fb698 96daab e7e9a8",
    "1b1127 461c32 77353a 965334 c5823c e5ad55 ffdb8f fff5bf",
]
SWATCHES = [["#" + s for s in row.split()] for row in SWATCHES]


def pt(x, y):
    return round(x), round(y)


class Bed:
    def __init__(self, species):
        self.k = species
        self.p = SWATCHES[species]
        self.random = Random(373211 + species * 1129)
        self.pick = self.random.choice
        self.uniform = self.random.uniform
        self.integer = self.random.randint
        self.layers = [Image.new("RGBA", (W + PAD * 2, H + PAD * 2)) for _ in range(3)]

    def layer(self, n):
        self.d = ImageDraw.Draw(self.layers[n])

    def color(self, i):
        return self.p[i] if type(i) is int else i

    def poly(self, points, tone):
        self.d.polygon([pt(*p) for p in points], fill=self.color(tone))

    def line(self, points, tone, width=1):
        self.d.line([pt(*p) for p in points], fill=self.color(tone), width=width, joint="curve")

    def pixel(self, p, tone):
        self.d.point(pt(*p), fill=self.color(tone))

    def shadow(self, ring, d=1):
        # Sink the lower right edge into a chip in the surrounding rock.
        outline = [(x + 1, y + d) for x, y in ring]
        self.poly(outline, 0)
        self.line(outline + outline[:1], 0, 2)
        self.poly(ring, 1)
        self.line(ring + ring[:1], 1, 3)

    def facet(self, x, y, r, tilt, value, spark=False):
        """Irregular copper or slate with a cut top plane and a cleaved foot."""
        sy = self.uniform(0.52, 0.72) if self.k == 0 else self.uniform(0.63, 0.9)
        side = r * self.uniform(0.89, 1.22)
        h = r * sy
        ux, uy = cos(tilt), sin(tilt)

        def v(a, b):
            return x + ux * a * side - uy * b * h, y + uy * a * side + ux * b * h

        # Uneven silhouettes keep adjacent folds from reading as matched gems.
        a = v(-1, self.uniform(-0.32, 0.18))
        b = v(self.uniform(-0.81, -0.47), self.uniform(-0.92, -0.66))
        c = v(self.uniform(-0.18, 0.27), self.uniform(-1.15, -0.95))
        d = v(self.uniform(0.59, 0.89), self.uniform(-0.86, -0.41))
        e = v(1, self.uniform(-0.2, 0.32))
        f = v(self.uniform(0.37, 0.81), self.uniform(0.65, 0.99))
        g = v(self.uniform(-0.38, 0.11), 0.92)
        h0 = v(self.uniform(-0.86, -0.57), self.uniform(0.31, 0.68))
        ring = [a, b, c, d, e, f, g, h0]
        m = v(self.uniform(-0.47, -0.16), self.uniform(-0.22, 0.05))
        n = v(self.uniform(0.17, 0.51), self.uniform(-0.37, 0.02))
        foot = v(self.uniform(0.05, 0.44), self.uniform(0.52, 0.76))
        self.shadow(ring, 2 if r > 6 else 1)
        self.poly(ring, 2)
        self.poly([a, b, m, g, h0], 3 + value)
        self.poly([m, n, foot, g], 2 + value)
        self.poly([n, d, e, f, foot], 3)
        self.poly([a, b, c, d, n, m], 4 + value)
        if r > 4:
            self.poly([b, c, v(0.11, -0.47), m], 5 + value)
            self.poly([v(0.11, -0.47), c, d, n], 4)
            self.line([m, n], 3 + value)
            self.line([n, foot], 1)
            self.line([foot, f], 2)
            self.line([h0, g], 1)
            if self.integer(0, 2) == 0:
                self.line([d, v(0.29, -0.42), v(0.45, -0.16)], 2)
            if self.k == 0:
                self.line([h0, v(-0.16, 0.39), v(0.21, 0.21)], 2)
        self.line([a, b], 4 + value)
        self.line([b, c], 6 if spark else 5)
        if spark:
            self.pixel(b, 7)
            if r > 6:
                self.pixel(v(-0.51, -0.67), 6)
                self.pixel(v(-0.36, -0.51), 6)
        if self.k == 1 and r > 5:
            self.line([f, foot], "#713238")
            self.pixel(v(0.57, 0.53), "#b86339")

    def crystal(self, x, y, h, lean, w, bright):
        a = (x - w * 0.57, y - 1)
        b = (x - w * 0.51 + lean * 0.68, y - h * 0.72)
        c = (x + lean, y - h)
        d = (x + w * 0.48 + lean * 0.8, y - h * 0.77)
        e = (x + w * 0.55, y - 1)
        f = (x, y + 0.7)
        m = (x + lean * 0.66 + 0.12 * w, y - h * 0.61)
        n = (x + w * 0.13, y - h * 0.17)
        self.shadow([a, b, c, d, e, f])
        self.poly([a, b, c, d, e, f], 2)
        self.poly([a, b, m, n], 4)
        self.poly([b, c, m], 6 if bright else 5)
        self.poly([c, d, m], 5 if bright else 4)
        self.line([b, a], 5)
        self.line([m, n], 3)
        self.line([m, d], 4)
        self.line([c, b], 7 if bright else 6)
        if bright:
            self.pixel(m, 6)
            self.pixel((x - w * 0.25 + lean * 0.5, y - h * 0.49), 6)

    def leaf(self, x, y, u, v):
        a = (x, y)
        b = (x + u * 0.54 + v * 0.29, y + v * 0.48 - u * 0.22)
        c = (x + u, y + v)
        d = (x + u * 0.53 - v * 0.26, y + v * 0.46 + u * 0.24)
        self.line([a, b, c, d, a], "#0b1e26", 2)
        self.poly([a, b, c, d], self.pick(["#194c3c", "#1f5d45", "#24573a"]))
        self.poly([b, c, (x + 0.4 * u, y + 0.4 * v)], self.pick(["#357955", "#458953", "#619750"]))
        self.pixel(c, "#83b65c")

    def bell(self, x, y, r):
        h = r * self.uniform(0.86, 1.36)
        u = x + self.uniform(-0.3, 0.3) * r
        v = y - h
        stem = [(x, y), (x + 1, y - h * 0.41), (u, v)]
        self.line(stem, 0, 4)
        self.line(stem, "#91b985", 2)
        self.line([(x - 1, y - 1), (u - 1, v)], "#d6db96")
        left = (u - r, v)
        b = (u - r * 0.73, v - r * 0.54)
        c = (u - r * 0.23, v - r * 0.83)
        d = (u + r * 0.48, v - r * 0.69)
        e = (u + r, v - r * 0.1)
        ring = [left, b, c, d, e, (u + r * 0.61, v + r * 0.24), (u - r * 0.49, v + r * 0.28)]
        self.shadow(ring)
        self.poly(ring, 2)
        self.poly([left, b, c, d, e, (u + r * 0.26, v - 0.12 * r), (u - r * 0.41, v + 0.06 * r)], 4)
        self.poly([b, c, d, (u + 0.12 * r, v - r * 0.31), (u - r * 0.59, v - r * 0.24)], 5)
        self.line([b, c, d], 6)
        self.line([left, (u - 0.31 * r, v + 0.06 * r), e], 5)
        self.pixel((u - r * 0.4, v - r * 0.4), 7)
        self.pixel((u + r * 0.48, v - r * 0.14), 6)

    def pepper(self, x, y, r):
        h = r * self.uniform(1.52, 2.16)
        bend = self.uniform(-0.74, 0.74) * r
        a = (x - r * 0.56, y + 0.2 * r)
        b = (x - r * 0.14, y - 0.24 * r)
        c = (x + r * 0.41, y)
        d = (x + bend * 0.36 + 0.39 * r, y + h * 0.45)
        e = (x + bend, y + h)
        f = (x + bend * 0.22 - r * 0.32, y + h * 0.62)
        self.shadow([a, b, c, d, e, f])
        self.poly([a, b, c, d, e, f], 3)
        self.poly([a, b, (x + r * 0.16, y + r * 0.48), e, f], 4)
        self.line([a, (a[0] + 1, y + h * 0.36), f], 5)
        self.pixel((a[0] + 1, y + h * 0.27), 6)
        self.line([(x - r * 0.49, y), (x, y - 1), (x + r * 0.42, y), (x + r * 0.12, y - 2)], "#82a642")
        self.line([(x, y), (x - 1, y - r * 0.59)], "#51833c")

    def artifact(self, x, y, r, lean):
        # Fractured spines, verdigris connectors and hammered brass remnants.
        if self.k == 5:
            direction = 1 if x % 5 > 2 else -1
            slope = ((x * 0.37 + y * 0.23) % 1.0 - 0.5) * 0.91
            line = [
                (x + u * r, y + (sin(2.6 * u + lean) * 0.29 * direction + u * slope) * r)
                for u in np.arange(-1, 1.21, 0.26)
            ]
            self.line(line, 0, 6)
            self.line(line, 2, 4)
            self.line(line, 4, 2)
            self.line([(u, v - 1) for u, v in line], 5)
            for u, v in line[1::2]:
                self.line([(u, v), (u + 1, v + 2), (u + 3, v + 3)], 6)
            self.pixel(line[-1], 7)
            self.facet(x + r * 0.48, y + r * 0.3, r * 0.36, lean, 0)
            if direction == 1:
                self.facet(x - r * 0.71, y + r * 0.23, r * 0.41, lean - 0.27, 0)
        elif self.k == 6:
            for i in range(4):
                u = x - 5 + i * 3
                v = y + self.integer(-2, 1)
                line = [(u, v - 4), (u, v + 2), (u + 3, v + 5)]
                self.line(line, 0, 3)
                self.line(line, 3)
                self.pixel((u, v - 3), 6)
            self.facet(x, y, 4, lean, 0)
            self.line([(x - 2, y), (x - 1, y - 2), (x + 1, y - 2)], 7)
        else:
            self.facet(x, y, r, lean, 1, True)
            self.line([(x - r * 0.52, y - 1), (x - 1, y + 2), (x + r * 0.55, y - 2)], 2, 2)
            self.line([(x - r * 0.52, y), (x - 1, y + 3), (x + r * 0.55, y - 1)], 5)
            self.poly([(x - 2, y - 2), (x, y - 4), (x + 2, y - 2), (x, y)], "#228579")
            self.pixel((x - 1, y - 2), "#86e5bd")
            if x % 4 > 2:
                self.facet(x + 2, y + 2, r * 0.53, lean - 0.29, 0)

    def clump(self, x, y, r, a, large):
        if self.k < 2:
            if large:
                n = self.integer(1, 2)
                for j in range(n):
                    s = self.pick([-1, 1])
                    u = x + r * s * self.uniform(0.67, 1.08)
                    v = y + r * self.uniform(-0.71, 0.25)
                    self.facet(
                        u, v, r * self.uniform(0.41, 0.65), a + self.uniform(-0.28, 0.35), 0, False
                    )
                self.facet(x, y, r, a, self.integer(0, 1), True)
                if self.integer(0, 2):
                    self.facet(x + r * self.uniform(-0.7, 0.8), y + r * 0.61, r * 0.39, a + 0.24, 0)
            else:
                self.facet(x, y, r, a, self.integer(0, 1), self.integer(0, 4) == 0)
        elif self.k == 2:
            if large:
                self.crystal(x + r * 0.49, y + r * 0.63, r * 1.37, 0.47 * r, r * 0.65, False)
                self.crystal(x - r * 0.53, y + r * 0.65, r * 1.21, -0.38 * r, r * 0.71, False)
            self.crystal(x, y + r * 0.59, r * self.uniform(1.68, 2.12), a * r, 0.87 * r, large)
            if large:
                self.facet(x - 1, y + r * 0.53, r * 0.38, a, 0)
        elif self.k == 3:
            for _ in range(4 if large else 2):
                self.leaf(x, y + r * 0.41, r * self.uniform(-1.36, 1.13), r * self.uniform(-1.11, 0.12))
            self.bell(x, y + r * 0.61, r * 0.86)
            if large and self.integer(0, 2):
                self.bell(x + r * 0.66, y + r * 0.68, r * 0.5)
        elif self.k == 4:
            for _ in range(5 if large else 2):
                self.leaf(x, y - r * 0.48, r * self.uniform(-1.32, 1.22), r * self.uniform(-0.87, 0.27))
            self.pepper(x, y - r * 0.57, r * 0.83)
            if large:
                self.pepper(x + r * 0.57, y - r * 0.34, r * 0.54)
        elif large:
            self.artifact(x, y, r, a)
        else:
            self.facet(x, y, r, a, self.integer(0, 1), False)

    def pockets(self):
        # Variable-radius rejection in a continuous, doubly periodic field.
        # Neither the sampling points nor their spacing align to the game grid.
        samples = []
        count = [117, 128, 151, 142, 153, 127, 116, 108][self.k]
        for _ in range(6000):
            if len(samples) == count:
                break
            x = self.uniform(0, W)
            y = self.uniform(0, H)
            u = x * tau / W
            v = y * tau / H
            stress = 0.52 + 0.23 * cos(4 * u - 5 * v + sin(7 * u)) + 0.19 * sin(3 * u + 4 * v + self.k)
            r = self.uniform(4.6, 7.45) * (0.95 + stress * 0.23)
            if self.k == 0:
                r *= 1.07
            if self.k in (3, 4):
                r *= 0.89
            if self.k == 7:
                r *= 1.15
            for a, b, other, _ in samples:
                dx = min(abs(x - a), W - abs(x - a))
                dy = min(abs(y - b), H - abs(y - b))
                if dx * dx + dy * dy < ((r + other) * 1.38) ** 2:
                    break
            else:
                samples.append((x, y, r, self.uniform(-0.46, 0.21)))
        return samples

    def paint(self):
        centers = self.pockets()
        self.layer(2)
        for x, y, r, a in centers:
            self.clump(x + PAD, y + PAD, r, a, True)
        # Smaller fragments on the shoulders extend the group into host rock.
        self.layer(1)
        satellites = []
        for x, y, r, a in centers:
            for _ in range(self.integer(1, 3)):
                t = self.uniform(0, tau)
                u = x + PAD + cos(t) * r * self.uniform(1.25, 2.02)
                v = y + PAD + sin(t) * r * self.uniform(0.9, 1.74)
                q = self.uniform(2.05, 3.81)
                if self.k in [3, 4] and self.integer(0, 1):
                    self.leaf(u, v, q * 1.7, q * self.uniform(-1.5, 0.5))
                    self.leaf(u, v, -q * 1.35, q * self.uniform(-1.5, 0.5))
                else:
                    self.clump(u, v, q, a + self.uniform(-0.36, 0.33), False)
                satellites.append((u, v, q))
        self.fill_gaps(satellites)
        self.support(centers, satellites)
        self.runners(satellites)
        self.layer(0)
        # Dust is near the value of the host rock. Only an occasional fleck
        # catches the same light as the exposed faces.
        for u, v, r in satellites:
            for _ in range(self.integer(4, 8)):
                x = u + self.uniform(-2.47, 2.47) * r
                y = v + self.uniform(-1.91, 1.91) * r
                if self.integer(0, 4) == 0:
                    self.pixel((x, y + 1), 1)
                    self.pixel((x + 1, y), 3)
                self.pixel((x, y), self.pick([1, 1, 2, 2, 2, 3, 3, 4]))
        for _ in range(610):
            self.pixel(
                (PAD + self.integer(0, W - 1), PAD + self.integer(0, H - 1)), self.pick([1, 2, 2, 3])
            )

    def support(self, centers, satellites):
        # Add clusters of gangue and living mycelium under the exposed faces.
        # Paths run from individual plants to their own siblings and never
        # follow game-cell edges. A second stream preserves the major forms.
        size = self.layers[0].size
        roots = Image.new("RGBA", size)
        growth = Image.new("RGBA", size)
        self.d = ImageDraw.Draw(roots)
        rng = Random(29524 + self.k)
        uniform, integer = rng.uniform, rng.randint
        if self.k in (3, 4):
            cold = self.k == 3
            penumbra = "#0c1723"
            root = "#234448" if cold else "#443239"
            light = "#4a765a" if cold else "#815136"
            leaf = "#658a51" if cold else "#708044"
            # A dense pad at the base gradually breaks into small stolons.
            for x, y, r, _ in centers:
                x += PAD
                y += PAD + r * (0.55 if cold else -0.61)
                m = r * 1.39
                self.poly(
                    [
                        (x - m, y + 1),
                        (x - m * 0.55, y - 3),
                        (x + 2, y - 2),
                        (x + m, y),
                        (x + 4, y + 3),
                        (x - m * 0.28, y + 4),
                    ],
                    penumbra,
                )
                for j in range(5):
                    u = x + uniform(-m, m)
                    v = y + uniform(-2, 2)
                    self.poly([(u - 3, v), (u, v - 2), (u + 4, v - 1), (u + 1, v + 2)], root)
                    self.line([(u - 3, v), (u - 1, v - 1), (u + 1, v - 1)], light)
                for u, v, q in satellites:
                    v += q * (0.55 if cold else -0.61)
                    dx, dy = u - x, v - y
                    if not 14 < dx * dx + dy * dy < 278:
                        continue
                    middle = (x + dx * 0.46 + uniform(-2, 2), y + dy * 0.5 + uniform(-3, 3))
                    tail = (x + dx * 0.82, y + dy * 0.79 + uniform(-1, 1))
                    strand = [(x, y), middle, tail, (u, v)]
                    self.line(strand, penumbra, 4)
                    self.line(strand, root, 2)
                    self.line([(x, y - 1), (middle[0], middle[1] - 1)], light)
                    bx, by = middle
                    if integer(0, 1):
                        turn = 1 if integer(0, 1) else -1
                        self.poly(
                            [
                                (bx, by),
                                (bx + turn, by - 4),
                                (bx + turn * 5, by - 6),
                                (bx + turn * 4, by - 2),
                            ],
                            "#255043",
                        )
                        self.line([(bx + turn, by - 2), (bx + turn * 5, by - 6)], leaf)
                    if integer(0, 1):
                        self.line([(bx, by), (bx - 2, by + 4), (bx, by + 6)], root)
                if integer(0, 3) == 0:
                    if cold:
                        self.bell(x - r * 0.81, y + 1, r * 0.46)
                    else:
                        self.pepper(x - r * 0.61, y + 1, r * 0.48)
                self.d = ImageDraw.Draw(growth)
                for j in range(integer(2, 4)):
                    u = x + uniform(-r * 0.85, r * 0.89)
                    v = y + uniform(-1, 2)
                    self.line([(u - 2, v + 1), (u, v), (u + 2, v)], penumbra, 2)
                    self.line([(u - 2, v), (u, v - 1)], light)
                    if integer(0, 3) == 0:
                        self.pixel((u - 1, v - 1), leaf)
                self.d = ImageDraw.Draw(roots)
        elif self.k in (0, 1, 2, 5, 6, 7):
            colours = [
                ("#172234", "#29394f", "#43586b", "#6e8190"),
                ("#2f212b", "#502d32", "#774334", "#b96b3f"),
                ("#14213c", "#203965", "#255488", "#5da5ce"),
                (),
                (),
                ("#1e2336", "#233c51", "#39556a", "#68999f"),
                ("#171e38", "#153446", "#2f5a5a", "#468a70"),
                ("#2a202b", "#47333a", "#815337", "#b97a43"),
            ][self.k]
            for x, y, r, _ in centers:
                x += PAD
                y += PAD
                for j in range(integer(4, 7)):
                    t = uniform(0, tau)
                    u = x + r * cos(t) * uniform(1.08, 1.96)
                    v = y + r * sin(t) * uniform(1, 1.61)
                    w = uniform(1.43, 4.29)
                    ring = [
                        (u - w, v),
                        (u - w * 0.38, v - w * 0.59),
                        (u + w, v - w * 0.42),
                        (u + w * 0.4, v + w * 0.23),
                        (u - w * 0.32, v + w * 0.59),
                    ]
                    self.poly(ring, colours[0])
                    self.poly([ring[0], ring[1], ring[2], (u, v)], colours[1])
                    self.line([ring[0], ring[1], (u, v - w * 0.55)], colours[2])
                    if integer(0, 2) == 0:
                        self.pixel((u - w * 0.4, v - w * 0.51), colours[3])
                # A few darker neighbouring chips overlap the lower contour.
                self.d = ImageDraw.Draw(growth)
                for j in range(integer(1, 2)):
                    u = x + r * uniform(-0.94, 0.98)
                    v = y + r * uniform(0.55, 0.88)
                    self.line([(u - 2, v + 1), (u, v), (u + 3, v)], colours[0], 2)
                    self.line([(u - 1, v), (u + 1, v - 1), (u + 2, v - 1)], colours[1])
                    self.pixel((u, v - 1), colours[2])
                self.d = ImageDraw.Draw(roots)
        self.layers[1] = Image.alpha_composite(roots, self.layers[1])
        self.layers[2] = Image.alpha_composite(self.layers[2], growth)

    def runners(self, satellites):
        # Dim runners reach between nearby fruiting bodies. Split the
        # length into independent roots, short leaves and curled rootlets.
        # These live beneath both the ink contour and the opaque canopy.
        self.mycelium = Image.new("RGBA", self.layers[0].size)
        if self.k not in (3, 4):
            return
        self.d = ImageDraw.Draw(self.mycelium)
        organic = self.k == 3
        dark = "#143939" if organic else "#442838"
        stem = "#3f7b5b" if organic else "#864731"
        tip = "#80a365" if organic else "#70883d"
        nodes = [(x, y + (0.48 if organic else -0.56) * r) for x, y, r in satellites]
        for j, (x, y) in enumerate(nodes):
            candidate = []
            for k, (u, v) in enumerate(nodes):
                if k == j:
                    continue
                a, b = u - x, v - y
                if a > W * 0.5:
                    a -= W
                if a < -W * 0.5:
                    a += W
                if b > H * 0.5:
                    b -= H
                if b < -H * 0.5:
                    b += H
                distance = a * a + b * b
                if 32 < distance < 512:
                    candidate.append((distance, k, a, b))
            if not candidate:
                continue
            _, _, a, b = min(candidate)
            t = self.pick([-1, 1])
            m = (x + a * 0.32 + t, y + b * 0.34 - t * 2)
            n = (x + a * 0.68 - t, y + b * 0.72)
            vine = [(x, y), m, n, (x + a, y + b)]
            self.line(vine, dark, 4)
            self.line(vine, stem, 2)
            self.line([(x + 1, y - 1), m], tip)
            u, v = m if j % 2 else n
            if j % 5 == 1:
                if organic:
                    self.bell(u, v, 2.5)
                else:
                    self.pepper(u, v, 2.7)
            else:
                self.leaf(u, v, t * self.uniform(2.6, 5.8), self.uniform(-4, -1.7))
            self.line([(u, v), (u + t, v + 3), (u + 3 * t, v + 4), (u + t * 2, v + 6)], stem)
        self.mycelium.putalpha(self.mycelium.getchannel("A").point(lambda v: round(v * 0.38)))

    def fill_gaps(self, satellites):
        # A broken-off fragment must remain identifiable. Evaluate uncovered
        # regions on a sliding window, displacing every supplemental grain.
        def mask(layer):
            return np.asarray(layer.getchannel("A"), dtype=float) / 255.0

        occupied = mask(self.layers[1]) + 0.52 * mask(self.layers[2])
        for y in range(PAD, H + PAD, 20):
            for x in range(PAD, W + PAD, 20):
                if occupied[y + 4 : y + 16, x + 4 : x + 16].sum() >= 25:
                    continue
                u, v, r = x + self.integer(6, 14), y + self.integer(6, 14), self.uniform(2.31, 3.82)
                self.clump(u, v, r, self.uniform(-0.51, 0.31), False)
                satellites.append((u, v, r))

    def finish(self):
        layers = []
        for i, raw in enumerate(self.layers):
            tile = Image.new("RGBA", (W, H))
            for x in (-W, 0, W):
                for y in (-H, 0, H):
                    tile.alpha_composite(raw, (x - PAD, y - PAD))
            if i == 0:
                tile.putalpha(tile.getchannel("A").point(lambda v: round(v * 0.67)))
            layers.append(tile)
        # Pigment under fractured edges is quantized into three penumbras.
        # Shadow centre falls down and right from the visible upper-left face.
        for i in (1, 2):
            mask = np.asarray(layers[i])[:, :, 3]
            shade = np.roll(mask, (1, 1), axis=(0, 1))
            rim = maximum_filter(shade, 3, mode="wrap")
            under = Image.new("RGBA", (W, H), self.p[1])
            under.putalpha(Image.fromarray((rim * 0.27).astype("uint8")))
            stain = gaussian_filter(mask.astype(float), sigma=(1.76, 3.44), mode="wrap")
            halo = Image.new("RGBA", (W, H), self.p[2])
            halo.putalpha(Image.fromarray(((stain // 39) * (19 if self.k == 1 else 16)).astype("uint8")))
            base = Image.alpha_composite(halo, under)
            layers[i] = Image.alpha_composite(base, layers[i])
        if self.k in (3, 4):
            roots = Image.new("RGBA", (W, H))
            for x in (-W, 0, W):
                for y in (-H, 0, H):
                    roots.alpha_composite(self.mycelium, (x - PAD, y - PAD))
            # Leave pre-existing opaque penumbras and face colours untouched.
            roots.putalpha(
                Image.fromarray(
                    np.where(np.asarray(layers[1])[:, :, 3] < 25, np.asarray(roots)[:, :, 3], 0).astype(
                        "uint8"
                    )
                )
            )
            layers[1] = Image.alpha_composite(roots, layers[1])
        return [im.resize((W * 2, H * 2), Image.Resampling.NEAREST) for im in layers]


def sheet():
    atlas = Image.new("RGBA", (W * 8, H * 12))
    for k in range(8):
        bed = Bed(k)
        bed.paint()
        for i, tile in enumerate(bed.finish()):
            atlas.paste(tile, ((k % 4) * W * 2, (k // 4 * 3 + i) * H * 2))
        print("完成资源", k + 1, "/ 8", flush=True)
    out = BytesIO()
    atlas.save(out, format="PNG", compress_level=7)
    return out.getvalue()


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, nargs="?", default=OUTPUT, help="可选的图集输出路径")
    parser.add_argument("--check", action="store_true", help="只检查现有文件与生成结果是否逐字节一致")
    args = parser.parse_args()
    image = sheet()
    if args.check:
        if not args.output.is_file() or args.output.read_bytes() != image:
            parser.exit(1, f"当前图集与生成结果不符，请重新生成 {args.output}\n")
        print("图集与生成结果一致", args.output)
    else:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_bytes(image)
        print("已生成矿床图集", args.output)


if __name__ == "__main__":
    main()
