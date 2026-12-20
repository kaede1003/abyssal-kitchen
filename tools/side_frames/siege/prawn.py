"""Lightning sails. Key frames are in anatomical coordinates (nose faces down).
The contacted heart and tail sockets settle at +8 and -14 in the open pose.
"""
from ink import *

# Beat, neck x, neck y, fan side, tail lift, sail flare,
# elbow x/y, sprung wrist x/y, club x/y and toe spread. Each side travels
# through this gesture at a different time, like two real folding hammers.
GATHER = [0, 0, 0, 0, 1, 0, 17, -3, 22, 5, 16, 13, .7]
CRUSH = [1, 0, 3, 0, -4, -.6, 17, 5, 13, 15, 3, 18, .13]
OPEN = [1, 0, 0, 0, 1, 1, 16, 3, 24, 0, 29, -8, .9]
STROKES = [
    [GATHER,
     [.09, 2, 2, -3, -2, 1, 20, 1, 15, 9, 7, 15, .12],
     [.22, -1, -1, 2, 0, -.4, 14, -6, 20, 1, 20, 10, .84],
     [.54, -.4, 1, 3, 2, 1, 18, 1, 24, 7, 18, 14, .72],
     [.84, .8, -1, -3, -1, -.1, 15, -5, 20, 2, 14, 10, .7],
     [1, *GATHER[1:]]],
    [GATHER,
     [.17, 2, 1, -7, 2, .9, 21, 2, 26, -6, 24, -15, .8],
     [.40, -2, -3, 11, 7, .1, 18, -7, 18, -16, 10, -20, .35],
     [.53, -2, -3, 8, 7, 1, 19, -8, 20, -16, 13, -22, .2],
     [.68, 1, -1, -7, 1, -.8, 21, -4, 25, 5, 30, 12, .77],
     [.84, 1, 1, -5, -3, -.93, 18, 2, 20, 10, 19, 20, .84],
     [.96, 0, 4, 2, -4, -.84, 15, 6, 11, 14, 1, 18, 0],
     CRUSH],
    [[0, *CRUSH[1:]],
     [.18, 1, 1, 6, 3, -.2, 16, 5, 21, 12, 13, 18, .2],
     [.51, -2, -4, -7, 5, .86, 15, 0, 23, 5, 27, 14, .9],
     [.81, 1, 1, 4, 0, 1, 17, 4, 24, -1, 28, -11, .65],
     OPEN],
    [[0, *OPEN[1:]],
     [.24, 0, 0, 3, 1, .72, 17, 2, 25, -2, 27, -11, .62],
     [.55, 0, 0, -2, -1, .1, 18, 4, 26, 2, 30, -5, .93],
     [.83, 0, 0, 3, 2, .7, 18, 2, 24, -1, 27, -9, .6],
     OPEN],
    # Swim up after a missed slam. Each tail snap precedes the folding
    # clubs; the wounded and armoured versions share the same sockets.
    [[0, *OPEN[1:]],
     [.17, -1, 1, -7, 3, .72, 19, 3, 28, 6, 30, 1, .81],
     [.39, 1, 4, 8, -4, -.55, 15, 6, 16, 14, 10, 21, .22],
     [.58, 0, 1, 1, 0, -.75, 12, 1, 13, 10, 9, 16, .3],
     [.81, -1, -2, -8, 4, .92, 20, -3, 27, -1, 22, 6, .85],
     [1, *GATHER[1:]]],
]
COUNT = [24, 28, 14, 18, 12]
SIZE = (88, 84)
ORIGIN = 44+43j


def draw_arm(c, s, root, pose, warm, angry):
    _, _, _, _, _, x, y, wx, wy, px, py, spread = pose
    a, b, p = x*s+1j*y, wx*s+1j*wy, px*s+1j*py
    v = norm(p-b)
    n = v*s*1j
    c.bone(root, a, 2.8, RED)
    c.bone(a, b, 2.35, PLUM, BRASS)
    c.stroke(MINT if angry else GOLD, .66, a, b)
    for i in range(3):
        at = between(a, b, .19+.25*i)
        wing = norm(b-a)*s*1j
        c.spear(at, at-wing*(5-i*.75)-norm(b-a)*2., 1.28, ORANGE if not i else RED)
    c.pin(a, 2.48, COPPER, GOLD)
    c.pin(b, 2.1, CLARET, RED)
    # Porcelain clubs: a ribbed barrel, fulcrum, two independently opened jaws.
    c.bone(b, p, 3.69, RED, FIRE)
    for j in range(3):
        e = between(b, p, .17+j*.25)
        c.stroke(PLUM, .8, e-n*3, e+.5*v, e+n*2.8)
        c.stroke(ORANGE, .71, e-n*3+v, e+1.5*v, e+n*2.7+v)
    for f in (-1, 1):
        jaw = p+n*f*(2.8+spread)
        tip = p+v*(6 if f==1 else 7)+n*f*(.6+spread*4)
        c.shape(FIRE if f>0 else CLARET, b+n*f, jaw-v*4+n*f, jaw+n*f, tip,
                p+v*1.5)
        c.spear(jaw, tip, 1.46, BONE if warm else GOLD, WHITE)
    c.pin(p, 3.16, CLARET, GOLD if warm else ORANGE)
    c.disk(p, 1.72, WHITE if warm else RED)
    c.disk(p-.7j, .77, BONE)
    return p


def paint(index, angry):
    cycle = 0
    while index >= COUNT[cycle]:
        index -= COUNT[cycle]
        cycle += 1
    k = index/(COUNT[cycle]-1)
    t = k*tau + (.43 if cycle==4 else 0)
    pose = keys(STROKES[cycle], k)
    x, y, bend, lift, flare = pose[:5]
    c = Ink(*SIZE, ORIGIN)
    hot = GOLD if angry else MINT
    head = x+1j*y
    if cycle == 3:
        # A second breathing beat under the damaged shell, clear of both sockets.
        head += .38j*sin(t*2)
    def spine(u):
        return head*(1-u) + (-17+lift)*1j*u + bend*u**1.7 + sin(pi*u)*sin(t+4*u)
    tail = spine(1)
    for i in range(-2, 3):
        start = tail+1.17*i
        ray = rect(16-abs(i)*1.1, -pi/2 + i*(.32+flare*.12) + bend*.043 + .13*sin(t+i))
        tip = start+ray
        c.spear(start, tip, 3.4, PETROL if i%2 else PLUM)
        c.stroke(VIOLET if i%2 else TEAL, 1.65, start-1j, start+ray*.77)
        c.stroke(hot, .73, start+ray*.44, start+ray*.82)
    hands = []
    for s in (-1, 1):
        # Swimming paddles fan back in a travelling wave, never as one rigid fin.
        for i in range(6):
            at = spine(.6-i*.072)
            root = at + s*4
            flutter = sin(t*2.0-i*.84+s*.6)
            tip = root + s*(12+flare*3+1.7*flutter+1.45*i) + 1j*(-14+2.82*i+flutter*1.8)
            c.spear(root, tip, 2.85, SEA if i%2 else PETROL, TEAL)
            c.stroke(hot, .82, between(root, tip, .56), between(root, tip, .86))
        for i in range(4):
            at = spine(.32-i*.14)+s*4
            phase = sin(t*(2 if cycle==1 else 3)-i*1.41+s)
            knee = at+s*(9+phase*1.5) + 1j*(-2+phase*2)
            toe = knee+s*(4+phase) + 1j*(4+phase*2)
            c.bone(at, knee, 1.52, RED)
            c.bone(knee, toe, 1.1, BRASS, GOLD)
            c.spear(toe, toe-2*s+3j, 1.2, GOLD)
        # In watch, the receiving hand stays up with a spare dart.
        phase = k-.046*step(.0,.09,k)*(1-step(.80,1.,k)) if s==-1 else k
        arm = keys(STROKES[cycle], phase)
        if cycle==0 and s==-1 and k<.32:
            arm = keys(STROKES[0], k*.25)
        hands.append(draw_arm(c, s, head+s*6, arm, cycle==1 and .3<k, angry))
    # Dorsal plates move around the spine. The lower pair separate in recovery.
    gape = 1-step(.06,.37,k) if cycle==4 else 1 if cycle==3 else step(.28,.92,k) if cycle==2 else 0
    for i in range(6):
        a = spine((5-i)/5)
        breadth = 4.75+.64*i+gape
        rung = a+3.35j
        c.shape(PLUM, a-breadth-2j, a-4j, a+breadth-2j, rung)
        c.stroke(ORANGE if i%2 else RED, 1.5, a-breadth-1j, rung, a+breadth-1j)
        c.disk(a-.9j, .86, hot)
    nose = head+11j-2*x
    for s in (-1, 1):
        cheek = head+s*(7.5+gape*1.6)+1.6j
        c.spear(head+3*s-3j, nose+s*1.5, 5.1, CLARET)
        c.spear(cheek, head+s*6-10j, 3.5, RED)
        c.spear(cheek, nose+2.5*s+2j, 3.6, ORANGE)
        feeler = [cheek]
        for j in range(9):
            feeler.append(feeler[-1]+s*(1.+.7*sin(t*2+j*.66+s)+flare*.73) + (2.52-.11*j)*1j)
        c.stroke(COPPER, 1., *feeler)
        c.stroke(GOLD, .53, *feeler[:8])
        eye = cheek+s*(2.+sin(t*2+s))+1j*(5.+cos(t+s))
        c.bone(cheek, eye, 1.48, BRASS, GOLD)
        c.pin(eye, 3.44, PETROL if not angry else RED, hot)
        c.stroke(INK, 1.26, eye-2j, eye-.85*s+1.4j)
        c.disk(eye-.9-1.3j,.78,WHITE)
        c.spear(nose+3.5*s-3j, nose+(1.+gape*2.4)*s+(4+sin(t*2))*1j, 2, BONE)
    c.shape(INK, head-4j, head+4.4, head+4j, head-4.4)
    c.shape(FIRE if not gape else GOLD, head-3j, head+3.4, head+3j, head-3.4, outline=GOLD)
    c.disk(head-.5j, .98, WHITE)
    return c.done(), coords(*hands, spine(.47))
