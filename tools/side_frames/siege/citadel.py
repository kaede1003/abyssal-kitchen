"""Mobile citadel. Separate cut-out torso animation, adaptive road legs
and the intact brass towers are composited around a pair of moving sockets.
"""
from ink import *

SIZE = (100, 64)
ORIGIN = 56+44j
COUNT = 24

# Each attack has a coil, an extended pose, and a follow-through.
# Units: face horizontal displacement, thorax lift, deck roll, carpus X/Y,
# pincer angle/opening. The body pitch is never an image transformation.
REST = (-1, .2, .0, -20, -8, -.22, .4)
MOVES = [
    # Lookout
    ((0, 1, -.035, -25, -6, -.19, .53),
     (-1, .4, .025, -23, -9, -.25, .62),
     (-2, -1, .04, -20, -8, -.24, .55)),
    # A gate charge opens with the shoulder pulled back, then spears low.
    ((4, -2, -.18, -14, -17, .86, .82),
     (-5, 1, .16, -34, -4, -.12, .1),
     (-4, -1.7, .1, -32, -2, -.16, .38)),
    # Stone throwing arm flings its payload over the raised head.
    ((3, 1, -.21, -10, -22, 1.22, .32),
     (-5, 3, .24, -31, -16, .23, 1.),
     (-5, .2, .14, -30, -4, -.24, .68)),
    # Crest and breaking undertow
    ((-1, -2, .11, -26, 1, -.08, .23),
     (-4, 4, .25, -29, -20, .79, .9),
     (-1, 4.4, .17, -21, -23, .84, .91)),
    # Gate clamps its pincers across a broad horizontal sweep.
    ((3, 2, -.11, -17, -14, .43, 1.),
     (-5, -1, .22, -32, -3, .02, .0),
     (-4, -2, .08, -29, -6, .04, .12)),
    # Shoulder launcher absorbing a very short recoil
    ((-2, 1, .11, -31, -13, .11, .18),
     (5, -1, -.29, -16, -10, .36, .93),
     (3, -2, -.18, -17, -12, .26, .5)),
    # Hammer arm rises, then drops to the bridge
    ((2, 4, -.19, -17, -23, .89, .52),
     (-5, -2.4, .24, -29, 1, .01, .14),
     (-3, -1.8, .17, -30, 1, .01, .01)),
    # Twin gate shears cutting up and across
    ((-2, -2, .17, -21, 0, .04, .94),
     (-4, 2, .04, -34, -7, .11, .12),
     (2, 4, -.12, -23, -21, .46, .33)),
    # Releasing the wound spring under the shell
    ((4, -2, -.24, -13, -9, .54, .27),
     (-2, 3.8, .26, -23, -21, .74, .94),
     (-4, 1.2, .09, -31, -11, .02, .64)),
    # Buckled leg and dropped secondary arm before the last choice
    ((2, 1.5, -.08, -20, -14, .39, .52),
     (-3, -1.8, .16, -27, 1, -.06, .52),
     (-2, -2.4, .21, -25, 1, .02, .65)),
]


def windup(index):
    profile, f = divmod(index, COUNT)
    if profile == len(MOVES):
        # Twelve weight transfers per 19-pixel stride. The arm counters
        # the mass of the tower as the opposite tripod hits the planks.
        u = tau*f/12
        return (-1.6+2*cos(u), 1.35*sin(2*u-.67), .10*sin(u),
                -22-4.8*cos(u), -7-4*sin(u), -.21+.29*sin(u+.6), .49+.16*cos(u))
    k = f/(COUNT-1)
    coil, strike, rebound = MOVES[profile]
    if profile == 0:
        return keys([[0,*REST], [.31,*coil], [.56,*strike], [.74,*rebound],
                     [1,*REST]], k)
    # Frame 15 is authored contact. Hold strong silhouettes before it, then
    # let the shell catch up behind the faster claw rather than snap back.
    start = between(REST[0], coil[0], .48)
    shoulder = [start, -.45, .03, -20, -10, .1, .6]
    stops = [[0,*REST], [.18,*shoulder], [.44,*coil], [.51,*coil],
             [15/23,*strike], [.78,*rebound], [1, *(rebound if profile==9 else REST)]]
    return keys(stops, k)


def shell(c, center, turn, t):
    c.disk(center, 18.42, INK)
    c.disk(center, 17.28, BRASS)
    c.disk(center, 16.23, SEA)
    for j in range(17):
        d = rect(1, j*tau/17 + turn)
        v = d*rect(1, tau/17)
        base = center+d*10.6
        tip = center + d*(17.8+sin(j*5.5)*.55)
        end = center + v*15.6
        c.shape(PETROL if j%2 else SEA, base, tip, end, center+v*11)
        c.stroke(TEAL if j%2 else JADE, .86, base+d, tip-d*1.3)
        c.stroke(BRASS if j%3 else GOLD, 1.19, tip, end)
        if j%2:
            c.disk(tip-2*d+2.4j*d,.69,GOLD)
    coil = [center+rect(1.7+i*.17,i*.21+turn*1.7) for i in range(58)]
    c.stroke(INK, 3.74, *coil)
    c.stroke(COPPER, 2.16, *coil)
    c.stroke(GOLD, 1.01, *(p-.45j for p in coil))
    c.pin(center, 2.57, JADE, MINT)


def arm(c, face, p, angle, opening):
    elbow = between(face, p, .54)-1j*(6.6+2*opening)
    c.bone(face, elbow, 3.45, COPPER)
    c.bone(elbow, p, 3.3, PETROL, TEAL)
    c.pin(elbow, 2.7, COPPER, BRASS)
    ray = -rect(1, angle)
    edge = ray*1j
    # Two toothed blades straddle a bronze pivot. A seaglass band marks
    # this as the winch arm, distinct from the shootable red foreclaw.
    for s in (-1, 1):
        n = edge*s
        hook = p+ray*9+n*(3.3+5.9*opening)
        point = p+ray*15+n*(.42+7.2*opening)
        c.shape(JADE if s>0 else PETROL, p-ray*3, p+n*5-ray,
                p+n*5.6+ray*2, hook+n*2.1, point, hook-n*1.6, p+n*1.17)
        c.stroke(BRASS, .93, p+n*4.4+ray, hook+n*1.36, point)
        c.spear(hook, point, 1.76, GOLD)
        for i in range(2):
            a = between(p,hook,.41+i*.25)
            c.spear(a+n*.58, a-n*1.85+ray*1.4, 1.06, BONE)
    c.pin(p, 4.35, SEA, BRASS)
    c.disk(p,2.56,INK)
    c.disk(p,1.66,MINT)
    c.disk(p-.57j,.81,WHITE)


def paint(index):
    f = index%COUNT
    t = tau*f/(COUNT-1)
    wave = sin(t + (index//COUNT)*.67)
    tx, up, roll, px, py, angle, opening = windup(index)
    tilt = roll+.013*sin(2*t)
    main = tx*.29 + (1.23-up+.36*wave)*1j
    face = main + tx - 8.6 - 2.2j
    anchor = 9.3 - 6.3j + main*.7 + 10*tilt
    p = px + py*1j + .56j*sin(2*t+.2+(index//COUNT)*.53)
    c = Ink(*SIZE, ORIGIN)
    arm(c, face, p, angle, opening)
    shell(c, anchor, tilt+wave*.11, t)
    # Curled abdomen. Lobed plates overlap and swing beneath the deck.
    for i in range(5, -1, -1):
        r = main+2+i*3.4+(2-.09*i*i)*1j
        c.pin(r, 5.81-i*.36, CLARET, RED if i%2 else FIRE)
        c.stroke(COPPER,.96,r-2-2j,r-.72+1.1j,r-2+2.25j)
        c.disk(r+1.5+.44j,.68,ORANGE)
    # The serrated brow and the mouthparts lead the shell on a power stroke.
    c.shape(CLARET, face-8+3j, face-6-3j, face+3-7j, main+7-3j,
            main+11+3j, main+4+7j, face-3+7j)
    c.shape(RED, face-7+2j, face-2-4j, main+6-3j, main+8+1j, main-2+5j, face-4+5j)
    for j in range(3):
        a = face+6+j*3.5
        c.spear(a, a+(3.12+j*.74)-1j*(5.7-j*.35),2.63,FIRE)
        c.stroke(ORANGE, .69, a-2+2j, a, a+2-2j)
    for j in range(2):
        a = face-2+j*3+2j
        c.spear(a, a-5+1j*(3.5+sin(2*t+2*j)),2.,GOLD)
        c.spear(a-3+1j, a-6-1j,1.45,BONE)
        lash = [a-1j]
        for i in range(8):
            offset = -.61-j*.59+.31*sin(t*2-i*.71+j)
            lash.append(lash[-1]+rect(2.71,pi-offset))
        c.stroke(INK,1.51,*lash)
        c.stroke(BRASS,.84,*lash)
        c.stroke(GOLD,.62,*lash[5:])
    for j in range(2):
        a = face-3+j*6+1j
        eye = a-1.95+1j*(-6.8-j-.81*sin(t*2+j)-up*.41)
        c.bone(a,eye,2.04,RED)
        c.pin(eye,3.25,CLARET,ORANGE)
        c.disk(eye-.7-.17j,2.32,INK)
        c.disk(eye-1.18-.56j,1.41,MINT)
        c.disk(eye-1.2-1.22j,.7,WHITE)
        c.spear(eye+3-1j, eye-3-1j*(2.2+opening),1.37,RED)
    return c.done(), [*coords(main,anchor,face,p),round(tilt,4)]
