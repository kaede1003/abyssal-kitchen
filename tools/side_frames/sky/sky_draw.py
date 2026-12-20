"""Draw two articulated cave creatures directly into RGBA animation sheets.

Run with Python 3.11+ and Pillow 11.3.0 from the project root:
    python tools/side_frames/sky/sky_draw.py
    python tools/side_frames/sky/sky_draw.py --verify
All coordinates are in the same local units as collision sockets. The joints,
body contours, layering and ink marks are re-drawn independently on every cel.
"""
from __future__ import annotations
import argparse
import hashlib
from math import cos, sin, pi, radians, hypot
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "game/art/side/sky"
TAU = pi * 2
INK = "#160e28"
GOLD = "#ffbf4a"
IVORY = "#fff4bf"
WHITE = "#ffffed"
RUST = "#813047"
MINT = "#91ffcc"
TEAL = "#25888c"
S = 4                       # paint at twice the exported resolution


def between(a, b, t):
    return a + (b - a) * t


def v(x, y):
    return complex(x, y)


def axis(degrees):
    a = radians(degrees)
    return complex(cos(a), sin(a))


def path(*points):
    return [v(x, y) for x, y in points]


def curve(u, keys):
    """Smoothly interpolate authored pose markers, preserving hit frames."""
    for (t0, p0), (t1, p1) in zip(keys, keys[1:]):
        if u <= t1:
            f = max(0., (u-t0) / (t1-t0))
            f = f*f*(3-2*f)
            return [between(a,b,f) for a,b in zip(p0,p1)]
    return keys[-1][1]


class Ink:
    def __init__(self, w, h):
        self.center = v(w/2,h/2)
        self.page = Image.new("RGBA", (S*w,S*h))
        self.pen = ImageDraw.Draw(self.page)

    def xy(self, p):
        r = p+self.center
        return round(r.real*S), round(r.imag*S)

    def line(self, color, size, *pts):
        self.pen.line([self.xy(p) for p in pts], color, max(1,round(size*S)), joint="curve")

    def shape(self, color, pts, stroke=INK, width=1.1):
        self.pen.polygon([self.xy(p) for p in pts], color)
        if stroke:
            self.line(stroke,width,*pts,pts[0])

    def oval(self, p, w, h, color, stroke=None, width=1.):
        self.pen.ellipse([self.xy(p-v(w,h)),self.xy(p+v(w,h))],color,
                         outline=stroke,width=max(1,round(S*width)))

    def dot(self, p, r, color):
        self.oval(p,r,r,color)

    def gem(self, p, size, color, lean=0, thin=.76):
        d = axis(lean)*size
        self.shape(color,[p-d*thin,p-1j*d,p+d*thin,p+1j*d],INK,.81)
        self.shape(WHITE,[p-d*.58*thin,p-.81j*d,p,p+.39j*d],None)

    def finish(self):
        w,h=self.page.size
        box=self.page.getbbox()
        if min(box[0],box[1],w-box[2],h-box[3]) < 3:
            raise ValueError(f"Cel crosses its boundary {box} of {w} × {h}")
        return self.page.resize((w//2,h//2),Image.Resampling.BOX)


# Bronze manta. The hammer, heat shutters, fan spars and tail carry separate
# offsets. There are two single-fin takes so the damaged side never flips.
COPPER = "#f28034"
MAGMA = "#ff4227"
BURN = "#bc3141"
DARK = "#39243c"
TARNISH = "#694354"
BRASS = "#b64b2d"
LIGHT = "#ffe579"


def forge_pose(i):
    # tip extent, wing sweep, head extension, jaw gape, tail lash, iris, heat
    if i>=72:
        # A hard stop on a real support. The piston bottoms out first,
        # buckling the fins against the anvil. Then the flukes spring back.
        return curve((i-72)/11,[
            (0,    (11,27,10, 1,  2,-1,  1)),
            (.18,  (32, 5,-5,11, 12, 2,  1)),
            (.34,  (37,-1,-8,14,  9, 3, .9)),
            (.56,  (15,22, 4, 4,-16, 0, .8)),
            (.81,  (29,11,-4, 7, 11, 2, .6)),
            (1,    (21,12, 0, 4,  0, 0, .2))])
    if i < 16:
        return curve(i/15,[
            (0,    (21,12, 0, 4,-1,  0, .2)),
            (.20,  (12,22,-2, 2, 5, -1, .3)),
            (.43,  (28,10,-4, 7,11,  0, .5)),
            (.72,  (36,-2,-5,13,-8,  2, .8)),
            (.86,  (37,-6,-4,14,-13, 3,  1)),
            (.935, (24, 9, 4, 5,-9,  1,  1)),
            (1,    (11,27,10, 1, 3, -1,  1))])
    if i < 26:
        return curve((i-16)/9,[
            (0,   (10,27, 9, 1,  4,-1,  1)),
            (.22, (30,12,-1,10, 13, 2, .8)),
            (.46, (19,20,-2, 3, -7, 1, .5)),
            (.76, (23,15, 1, 5,  3, 0, .3)),
            (1,   (21,12, 0, 4, -1, 0, .2))])
    if i < 36:
        return curve((i-26)/9,[
            (0,   (20,16,-1, 3,  1,1,.2)),
            (.19, (34, 2,-3, 9,  8,0,.6)),
            (.40, (10,29, 7, 1, -2,1,.9)),
            (.64, (12,27, 8, 2, -5,1,.8)),
            (.84, (29, 5, 1, 8,-10,1,.5)),
            (1,   (21,13, 0, 4,  1,0,.3))])
    if i < 48:
        return curve((i-36)/11,[
            (0,    (19,11,-2, 5,  5,0,.2)),
            (.30,  (12,20,-4, 2,-10,1,.4)),
            (.69,  (27,10,-5,11, 15,4,.8)),
            (.86,  (30, 7,-6,14, 10,5, 1)),
            (1,    (11,27,10, 1,-11,0, 1))])
    if i < 60:
        return curve((i-48)/11,[
            (0,    (12,26, 9, 2,-10,0, 1)),
            (.21,  (21,13,-2, 7,  8,2,.5)),
            (.51,  (29, 8,-3,14, 16,4,.8)),
            (.76,  (23,14, 1,11,-14,5, 1)),
            (.91,  (20,16, 3, 8, -6,3, 1)),
            (1,    (10,26, 9, 1, 11,0, 1))])
    return curve((i-60)/11,[
        (0,    (11,26, 8, 2, 11,0, 1)),
        (.22,  (29,10,-2, 9,-13,3,.6)),
        (.49,  (23,16,-4,10,  6,4,.4)),
        (.74,  (25,12,-3,11, -3,5,.4)),
        (1,    (22, 9,-1, 8,  3,4,.3))])


def forge(index):
    painter=Ink(84,84)
    line,shape,dot,gem=painter.line,painter.shape,painter.dot,painter.gem
    mask=index//36
    i=index%36 if mask<3 else index-72
    if index>=144:
        mask,k=divmod(index-144,12)
        i=72+k
    molten=mask==3
    span,sweep,head,jaw,lash,iris,heat=forge_pose(i)
    t=i*.57
    # Twin articulated tail spines. The one near the camera overlaps the far one.
    for side in (-1,1):
        points=[]
        for j in range(13):
            u=j/12
            x=-9-u*(27.-.33*abs(lash))
            y=side*(1+u*(3+4*heat))+u*(lash*u+sin(t-j*.44+side*.54)*3)
            points.append(v(x,y))
        line(INK,3.1,*points)
        line(COPPER,1.26,*points)
        for j in range(2,12,2):
            dot(points[j],1.58,INK)
            dot(points[j],1.1,BRASS if j%3 else MAGMA)
            dot(points[j]-.45j,.49,LIGHT)
        gem(points[-1],3, MAGMA if molten else COPPER, 85+lash)
    for side in (-1,1):
        d=1j*side
        offset=.9*sin(i*.68+side*.79)
        root=-7+7*d
        inner=6+5*d
        broken=molten or (mask==1 and side==1) or (mask==2 and side==-1)
        if not broken:
            # Multiple articulated ribs deploy into a pleated bellows. Draw the
            # rear edge first; the fore spar crosses the trailing ribs on a dive.
            tips=[]
            for j in range(5):
                u=j/4
                tip=(-sweep+1-11*u)+d*(span*(1-u*.54)+offset+sin(u*pi)*2.6)
                tips.append(tip)
            shape(DARK,[inner,between(inner,tips[0],.47)+4+d,*tips,-14+2*d,-8],INK,1.35)
            for j in range(3,-1,-1):
                a=inner-j*3.7
                b=tips[j]
                c=tips[j+1]
                point=between(a,(b+c)/2,.67)-1.2*d
                shape([BRASS,BURN,RUST,TARNISH][j],[a,b,point,c,a-4],INK,.75)
                line(COPPER if j%2 else MAGMA,1.4,a,b)
                line(LIGHT,.59,a,between(a,b,.81))
                chip=between(a,b,.54)
                line(GOLD,1.1,chip,chip+between(1.3,2.8,heat)*d-1.5)
            elbow=between(inner,tips[0],.48)+4+d
            shape(COPPER,[inner+3,elbow+2,tips[0],elbow-3,root],INK,1.13)
            line(IVORY,.93,inner+2,elbow+1,tips[0])
            dot(elbow,2.3,INK);dot(elbow,1.65,BRASS);dot(elbow-.36j,1,LIGHT)
        else:
            pivot=-11+(8+iris)*d
            spur=-sweep*.55-14+(span*.53+offset)*d
            shape(BURN,[inner,pivot+4*d,spur,pivot-4*d,root-5],INK,1.34)
            line(GOLD,1.34,inner,pivot+3*d,spur)
            for j in range(3):
                vent=(-12+j*4)+(6+j*.4)*d
                jet=vent-(3+heat*5)+d*(3+2*sin(t+side+j))
                shape(MAGMA,[vent+2,jet,vent-2,vent-d],None)
                line(LIGHT,.72,vent,between(vent,jet,.6))
            dot(pivot,2.5,INK);dot(pivot,1.62,GOLD);dot(pivot,.8,MAGMA)
        # Sliding plates and a curved horn on either side of the snout.
        cheek=11+.65*head+4*d
        point=20+head+(3+jaw)*d
        base=-14+.2*head
        shape(BRASS if side>0 else COPPER,[base-4,base+4*d,-5+9*d,5+10*d,
              cheek+2*d,cheek+6-3*d,9+.84*head-1.6*d,base-2*d],INK,1.26)
        line(LIGHT if side<0 else GOLD,1.26,base+3*d,-4+8.5*d,5+9*d,cheek+1*d)
        for j in range(3):
            a=-12+j*3.15
            line(DARK,1.69,a+.5*d,a+1.1+j*.53+(3.5+j*.99)*d)
        shape(COPPER,[cheek-3+2*d,cheek+1+5*d,point,point-1.4-3.5*d,cheek+3-d],INK,1.04)
        line(IVORY,1.,cheek+1+4*d,point)
        line(BURN,1.24,cheek+1+2*d,point-2-d)
    # The impact plunger is a separate joint, including its sliding guide.
    x=13+head*.69
    shape(DARK,[6-3j,x+5-2j,x+5+2j,6+3j],INK)
    line(GOLD,.91,4,x+5)
    shape(COPPER,[x+3-3j,x+5-4j,x+8-2j,x+8+2j,x+5+4j,x+3+3j],INK,.93)
    line(IVORY,.89,x+6-2j,x+6+2j)
    for side in (-1,1):
        eye=max(12.8,x)+side*3.35j
        line(INK,3.8,eye-3+side*1j,eye+3-side*1j)
        line(LIGHT,1.54,eye-2+side*.7j,eye+2-side*.5j)
        dot(eye,1.15,MAGMA);dot(eye-.27j,.73,WHITE)
    # Six separately hinged valves, visibly opening onto the molten core.
    open_heart=60<=i<72
    rim=9.2 if molten else 7.1
    spin=(i%12)*5+heat*39
    painter.dot(0,rim+1.5,INK);painter.dot(0,rim+.37,GOLD);painter.dot(0,rim-.62,RUST)
    for j in range(6):
        a=axis(spin+60*j)
        hinge=a*(rim+iris*.84)
        tip=hinge+a*(2+iris*.49)+a*1j*(.76+iris*.58)
        shape(TARNISH,[hinge-a*2.35,hinge-a*3.3j,tip,hinge+a*3.3j],INK,.78)
        line(COPPER,1.27,hinge-2.66j*a,tip)
        dot(hinge,1.07,GOLD)
    center=rim-3.3+iris*.61
    dot(0,center+.85,INK);dot(0,center,TEAL if open_heart else MAGMA)
    gem(0,center*.92,MINT if open_heart else LIGHT,0)
    # Copper inner bezel and six rivets keep the crown visible at native scale.
    for j in range(6):
        p=axis(spin+60*j+30)*(center+.55)
        dot(p,.53,GOLD)
    return painter.finish()
# Flower-backed owl. Angles below are *anatomical* changes. The near and far
# wings lead by different amounts. The hooked feet reach after the shoulders.
PLUMES=[
    ("#9b284d","#f95036","#ff9943","#ffdf85"),
    ("#58215e","#9a5bea","#ed8ddd","#ffdaff"),
    ("#0c5978","#17a4a7","#76ecc0","#f4feaf"),
]


def owl_pose(i):
    # wing lift, span, head thrust, chin, talon reach, tail elevation, crest flare, gape
    if i>=100:
        # Returning to the perch after a normal strike or a failed feed.
        # Pull in the feet, scoop twice and turn past the viewer to brake.
        return curve((i-100)/11,[
            (0,   (173,24, 0, 2,.13,  2,.1,.1)),
            (.18, (277,32, 1,-4,.18,-13,.8,.3)),
            (.37, (144,30, 8, 1,.09,  9,.3,.1)),
            (.53, (209,34, 7, 0,.08, -4,.1,.2)),
            (.72, (285,30,-3,-3,.64,-11,.8,.4)),
            (.89, (174,24, 0, 2,.30, 14,.6,.3)),
            (1,   (210,29, 1, 0,.10,  2,.4,.1))])
    if i<10:
        a=i*TAU/10
        return (212+38*sin(a),28+3*cos(a),1.6*cos(a),2*sin(a),.08+.06*sin(a),
                7*cos(a),.35+.18*sin(a-.4),.11)
    if i<30:
        # Exactly 51 percent of the pounce is anticipation in wild_crown.gd.
        return curve((i-10)/19,[
            (0,  (218,29,  1, 0,.10,  3,.4,.1)),
            (.18,(161,22, -5, 4,.04, -9,.1,.0)),
            (.34,(230,31, -6, 2,.08,  6,.6,.1)),
            (.47,(281,35, -5,-4,.27, 15,1.,.7)),
            (.53,(269,36, -3,-5,.34, 12,1.,.9)),
            (.66,(182,34,  7, 1,.48,-11,.3,.4)),
            (.78,(153,31,  8, 4,.86, -5,.1,.4)),
            (.91,(215,32,  5,-2,1.0,  9,.4,.9)),
            (1,  (264,30,  3, 2,1.0,  3,.9,1.))])
    if i<46:
        # Braking, banking and returning from the flower to the entrance.
        return curve((i-30)/15,[
            (0,   (264,30, 2, 2,.9,  4,.9,.7)),
            (.14, (304,27,-2,-3,.4,-10,.8,.2)),
            (.32, (252,36,-5,-4,.1,-12,1.,.4)),
            (.47, (180,36, 5, 2,.2, 11,.4,.5)),
            (.60, (142,28, 7, 3,.6,  7,.1,.2)),
            (.80, (196,30, 6, 0,1., -8,.3,.4)),
            (1,   (271,33, 1, 1,1., 10,.8,.9))])
    if i<58:
        return curve((i-46)/11,[
            (0,   (269,30, 2, 1,1.,  5,.9,.9)),
            (.17, (293,29,-2,-5,.7,-14,.9,1.)),
            (.43, (150,26,-1, 3,.2, -7,.4,.4)),
            (.70, (183,23, 0, 2,.12, 5,.2,.1)),
            (1,   (169,24, 0, 3,.10, 3,.1,.0))])
    if i<74:
        return curve((i-58)/15,[
            (0,  (178,24,-1, 2,.1,  2,.1,.0)),
            (.23,(237,29,-3,-2,.1,  7,.4,.3)),
            (.45,(276,34,-5,-5,.3,-10,.7,.4)),
            (.68,(288,36,-4,-1,.4,-14,1.,.9)),
            (.81,(268,36,-1,-2,.5, -7,1.,1.)),
            (.94,(177,31, 9, 2,.7, 13,.6,.8)),
            (1,  (148,29, 6, 4,.9,  8,.3,.4))])
    if i<94:
        # Each scoop starts with a high beat, followed by a forward reach.
        return curve((i-74)/19,[
            (0,  (168,24, 0, 3,.1,  2,.3,.0)),
            (.19,(261,33,-1,-2,.3,  9,.6,.1)),
            (.36,(149,29, 3, 5,.4,-10,.5,.4)),
            (.54,(265,32, 0,-4,.2,  1,.7,.3)),
            (.72,(158,34, 7, 4,.7, 10,.7,.4)),
            (.88,(230,34, 6, 6,.8, 12,.8,.7)),
            (1,  (206,31, 8, 8,.9, 15,1.,1.))])
    return curve((i-94)/5,[
        (0,   (147,29, 7, 5,.8, 8,.3,.4)),
        (.41, (291,29,-5,-5,.3,-9,.8,.8)),
        (.78, (201,29, 0, 3,.1, 3,.3,.1)),
        (1,   (214,28, 1, 0,.1, 6,.4,.1))])


def owl(i, variant, crown):
    painter=Ink(100,92)
    line,shape,dot,gem,oval=painter.line,painter.shape,painter.dot,painter.gem,painter.oval
    shadow,color,peach,rim=PLUMES[variant]
    lift,reach,thrust,chin,grab,lash,flare,gape=owl_pose(i)
    wave=i*.73
    droop=.5 if 49<=i<58 else 0
    body=v(thrust*.32,chin*.24)
    shoulder=body-3-3j
    turn=0.
    if 30 <= i < 36:
        turn=[.0,.48,.91,.86,.41,0.][i-30]
    if 107<=i<112:
        turn=[.36,.87,.91,.42,0.][i-107]
    skull=v((12+thrust)*(1.-turn),chin-4)
    shoulder-=6*turn

    hip=body-7+3j

    def feather(a,b,width,middle,tip,under=RUST,crest=True):
        d=b-a
        n=d/abs(d)*1j*width
        left=a+.26*d-.77*n
        right=a+.69*d+n
        shape(under,[a-.11*d,left,a+.61*d-n,b,right,a+.27*d+.85*n],INK,.93)
        shape(middle,[a,left,a+.61*d-.8*n,b-.07*d,a+.71*d-.22*n,a+.34*d+.49*n],None)
        if crest:
            shape(tip,[b-.37*d-.66*n,b-.018*d,b-.23*d+.5*n,b-.15*d-.18*n],None)
        line(INK,.51,a+.06*d,a+.69*d)
        line(tip,.65,left,a+.59*d-.86*n)

    def wing(far):
        anchor=shoulder+(6+12*turn-2j if far else 0)
        angle=lift+(39+6*cos(wave) if far else 0)
        if far:angle+=84*turn
        extent=(reach*(.86+.13*turn) if far else reach)
        elbow=anchor+axis(angle+27)*9.7
        wrist=elbow+axis(angle-34)*7.8
        extent=max(21,extent)
        pale=peach if far else rim
        ink=shadow if far else color
        # The outer primaries sweep clear of one another when the wrist opens.
        tips=[]
        for j in range(8):
            u=j/7
            amp=extent*(.73+.29*sin((u+.1)*2.29))
            span=43+flare*35
            tips.append(anchor+axis(angle+13-span*(1-u)+2*sin(i*.74-j*.46))*amp)
        shape("#301934",[anchor,*[between(anchor,tip,.72) for tip in tips],wrist,elbow],INK,1.11)
        line(INK,6,anchor,elbow,wrist)
        line(ink,3.6,anchor,elbow,wrist)
        for j in range(8):
            a=between(anchor,wrist,.21+.59*j/7)
            feather(a,tips[j],2.96 if far else 3.29,
                    ink if j%3 else peach,pale,shadow if j%2 else "#45204e")
        for j in range(5):
            tip=between(anchor,tips[j+2],.72)
            feather(anchor+axis(angle)*4,tip,3.2,ink,pale,shadow,False)
        line(INK,1.4,anchor,elbow,tips[-1])
        line(rim if not far else peach,.85,anchor,elbow,tips[-1])
        dot(elbow,2.37,INK);dot(elbow,1.6,GOLD);dot(elbow-.48j,.85,IVORY)

    def leg(far):
        start=body+v(-3 if far else 2,5)
        take=grab*(.86 if far else 1)
        knee=start+v(1+6*take,5-2*take)
        foot=knee+v(-3+17*take*(1-turn),2+1.9*sin(take*pi)+turn*3)
        line(INK,5.6,start,knee,foot)
        line(BRASS if far else GOLD,3.0,start,knee,foot)
        feather(start-3j,knee+2,3.62,shadow,peach,"#442344",False)
        for j in range(3):
            a=foot+v(0,j*1.5-1.5)
            b=a+axis(-22+j*22-take*7+turn*(121 if far else 28))*(4.7+4.3*take)
            shape(BRASS if far else GOLD,[a-2j,b-1.2j,b+2+2j,b+1+4j,b+1j,a+1j],INK,1.04)
            line(IVORY,.87,a-1j,b-.68j,b+1.26+1.33j)

    # Whip-like tail plumes follow the body with a delayed independent curve.
    for j in (-1,0,1):
        pts=[]
        for n in range(10):
            u=n/9
            x=-u*(35-abs(j)*6)*(1-.69*turn)
            y=-lash*u*u+sin(wave-j*.72-u*4)*u*3.2+j*6*u+14*turn*u
            pts.append(hip+v(x,y))
        line(INK,2.76,*pts)
        line(color if j else GOLD,1.46,*pts)
        feather(pts[0],pts[6],3.76,shadow,peach,"#392342")
        gem(pts[-1],2.03,peach if j else GOLD,36)
    wing(True)
    leg(True)
    # The shoulder is on its own arc rather than the axis of the bill.
    oval(body,16.2,11.6,"#392038",INK,1.54)
    oval(body+1-1j,14.8,10.5,shadow)
    shape(peach,[hip-4,skull-4-2j,skull+4j,body+7+9j,body-1+10j,body-6+7j],INK)
    for j in range(4):
        a=body+v(j*3-4,1-.25*j)
        feather(a,a+v(-5+j,6+sin(j*.76)*3),2.54,peach if j%2 else color,rim,shadow,False)
    # The living mantle sprouts in place of the crest. Its stamens deploy
    # towards the hive while the small chest capsule remains aimable.
    if not crown:
        root=shoulder+2
        for j in range(7):
            direction=axis(142+18*j+6*sin(wave+j*.43)+flare*11)
            length=18+flare*9+3.5*sin(j*.58)
            tip=root+direction*length
            feather(root,tip,3.9,"#2f9880" if j%2 else "#578c41",MINT,"#175350")
            if j%2:
                bead=tip+direction*2.4
                line(GOLD,1.1,tip,bead)
                dot(bead,2.18,INK);dot(bead,1.52,GOLD);dot(bead-.5j,.81,IVORY)
    wing(False)
    leg(False)
    # Ear tufts and four rings of contrasting plumage frame an owl facial disc.
    for j in (-1,1):
        a=skull+v(j*5,-4)
        b=a+v(j*(6+flare*3)-2,-8-3*flare)
        feather(a,b,4.28,color,rim,shadow)
    oval(skull,12.3,10.83,shadow,INK,1.42)
    oval(skull+1-.4j,10.97,9.51,peach,INK,.77)
    for j in (-1,1):
        eye=skull+v(3.12*(1.-turn)+4.85*j,-.42+(1.7*grab-1.)*j)
        factor=1. if j<0 else .72+.28*turn
        oval(eye,6.22*factor,6.95,rim)
        if droop and (i in [50,53,55]):
            line(INK,1.69,eye-3,eye+.7j,eye+3)
        else:
            oval(eye+.38j,4.45*factor,4.56,INK)
            oval(eye+.9j,3.17*factor,3.08,"#ff8f21" if flare<.8 else "#fa3b20")
            dot(eye+.92j+.58,1.89*factor,INK)
            dot(eye-.55j-.36,1.07,WHITE)
        brow=eye+v(2.8*j,-3.5-1.6*flare)
        line(INK,2.66,brow+j*2,eye-1.43j-3*j)
        line(IVORY,.97,brow+j*2-1j,eye-2.58j-3*j)
    beak=skull+3.82-4.9*turn+1.73j
    shape("#5f1230",[beak-2,beak+4,beak+2+(4+gape*4)*1j,beak-1+3j],INK)
    shape(GOLD,[beak-2,beak+1-2j,beak+5+1j,beak+3+4j,beak+2+2j],INK,.75)
    line(IVORY,.92,beak,beak+1-1j,beak+3.5+.5j)
    # Independent crown petals separate at the pivot just before the pounce.
    top=skull-7j
    if crown:
        for j in (-2,2,-1,1,0):
            heading=axis(267+j*(22+flare*8)+sin(i*.41+j)*4)
            tip=top+heading*(10+3*flare-abs(j)*1.67)
            feather(top+1.4j,tip,2.9,color,rim,shadow)
            dot(tip,1.22,GOLD);dot(tip-.3j,.69,WHITE)
        gem(top+.61j,3.38,GOLD)
    else:
        for j in (-1,1):
            line(INK,1.46,top+2*j,top+3*j-2.2j)
        gem(top+.48j,2.6,MINT)
        # Petals follow the torso, the game's glowing counter point remains
        # in world space so shots always meet the exact combat socket.
        seat=(-5 if 74<=i<94 else 5)+1.4j
        for j in range(5):
            ray=axis(j*72+11*sin(i*.56))
            feather(seat,seat+ray*6.7,2.5,"#359872",MINT,"#1e5e68")
        gem(seat,3.53,MINT)
    return painter.finish()


def check_attachment(pose, label):
    """Every visible pixel must connect to the torso through eight neighbours."""
    w,h=pose.size
    mask=bytearray(pose.getchannel("A").point(lambda a: int(a>40)).tobytes())
    # The drawing bounds check guarantees an empty outermost row and column.
    start=(h//2)*w+w//2
    if not mask[start]:
        raise ValueError(f"Empty torso at {label}")
    stack=[start]
    mask[start]=0
    offsets=(-w-1,-w,-w+1,-1,1,w-1,w,w+1)
    while stack:
        pos=stack.pop()
        for delta in offsets:
            at=pos+delta
            if mask[at]:
                mask[at]=0
                stack.append(at)
    if any(mask):
        raise ValueError(f"Detached body pixels in {label}")


def bake(file, columns, count, draw, verify):
    w,h = draw(0).size
    atlas=Image.new("RGBA",(columns*w,((count+columns-1)//columns)*h))
    unique=set()
    for i in range(count):
        pose=draw(i)
        if verify:
            check_attachment(pose,f"{file}[{i}]")
        unique.add(hashlib.sha256(pose.tobytes()).digest())
        atlas.paste(pose,(i%columns*w,i//columns*h))
    if len(unique)!=count:
        raise ValueError(f"Duplicate frame in {file}")
    dest = OUT / (file+".png")
    if verify:
        with Image.open(dest) as existing:
            if existing.size!=atlas.size or existing.tobytes()!=atlas.tobytes():
                raise ValueError(f"{file} must be rebuilt")
    else:
        atlas.save(dest,compress_level=8)
    print(file,atlas.size,len(unique),hashlib.sha256(atlas.tobytes()).hexdigest())


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify",action="store_true",help="Compare exact uncompressed RGBA pixels")
    args=parser.parse_args()
    OUT.mkdir(parents=True,exist_ok=True)
    bake("sky_forge",12,180,forge,args.verify)
    for choice in range(3):
        for intact in (True,False):
            stem=f"sky_owl_{choice}_" + ("crest" if intact else "bloom")
            bake(stem,10,70 if intact else 112,
                 lambda k: owl(k+42 if intact and k>=58 else k,choice,intact),args.verify)
