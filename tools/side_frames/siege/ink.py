"""Vector ink at 6x, area sampled to 3 atlas pixels per cave pixel."""
from math import sin, cos, pi, tau, floor
from cmath import rect
from PIL import Image, ImageDraw

# Shared inks from intercept_run_art and reef_king_art.
INK, DARK, PLUM = "#100e27", "#262044", "#482044"
CLARET, RED, FIRE, ORANGE = "#801e3e", "#bf3645", "#f46039", "#ffa642"
COPPER, BRASS, GOLD, BONE = "#953e34", "#db8242", "#ffd271", "#fff6ce"
SEA, PETROL, JADE, TEAL = "#153350", "#16556d", "#148382", "#22b8a4"
MINT, WHITE, VIOLET, SKY = "#69ffdc", "#fffdeb", "#9c63db", "#68d4ff"


def between(a, b, k):
    return a + (b-a)*k


def step(a, b, v):
    k = min(1, max(0, (v-a)/(b-a)))
    return k*k*(3-2*k)


def keys(stops, k):
    for a, b in zip(stops, stops[1:]):
        if k <= b[0]:
            u = step(a[0], b[0], k)
            return [between(x, y, u) for x, y in zip(a[1:], b[1:])]
    return stops[-1][1:]


def norm(p):
    return p/abs(p) if p else 1


def coords(*items):
    return [round(v, 3) for pt in items for v in (pt.real, pt.imag)]


class Ink:
    def __init__(self, w, h, origin):
        self.image = Image.new("RGBA", (w*6, h*6))
        self.pen = ImageDraw.Draw(self.image)
        self.origin = origin

    def done(self):
        return self.image.resize(tuple(x//2 for x in self.image.size), Image.Resampling.BOX)

    def at(self, p):
        p = (self.origin + p)*6
        return round(p.real), round(p.imag)

    def disk(self, p, r, tone):
        self.pen.ellipse([self.at(p-r*(1+1j)), self.at(p+r*(1+1j))], tone)

    def stroke(self, tone, w, *pts):
        self.pen.line([self.at(p) for p in pts], tone, round(w*6), joint="curve")

    def shape(self, tone, *pts, outline=INK, w=.78):
        self.pen.polygon([self.at(p) for p in pts], tone)
        if outline:
            self.stroke(outline, w, *pts, pts[0])

    def pin(self, p, r, base, hot=GOLD):
        self.disk(p, r+.88, INK)
        self.disk(p, r, base)
        self.disk(p-.17*r-.26j*r, .72*r, hot)
        self.disk(p-.32*r-.52j*r, max(.31, .26*r), WHITE)

    def spear(self, a, b, r, tone, light=BONE):
        d = norm(b-a)
        self.shape(tone, a-1j*d*r, a-d*r*.5, a+1j*d*r, b)
        self.stroke(light, .5, a-d*r*.56j, between(a, b, .7))

    def bone(self, a, b, r, main, hot=ORANGE):
        d = norm(b-a)
        n = 1j*d*r
        self.shape(main, a-d*r*.73, a-n, b-n*.78, b+d*r*.56, b+n*.82, a+n)
        self.stroke(hot, .63, a-n*.52, between(a, b, .86)-n*.4)
        self.stroke(INK, .44, a+n*.43, between(a, b, .7)+n*.33)
