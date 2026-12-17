"""Original music for 深渊厨房. Run with no arguments, or pass track IDs to reprint."""
import sys

import numpy as np
from scipy import ndimage, signal

from synth import (RATE, OUT, TAU, db, delay, drum, encode, exp, filt, noise,
                   place, rng, room, sin, smooth, sweep, timeline, voice)


def midi(label):
    if not isinstance(label, str):
        return label
    return 12 * (int(label[-1])+1) + (0,2,4,5,7,9,11)["CDEFGAB".index(label[0])] + label.count("#") - label.count("b")


# Smooth independently voiced upper tones, separate roots for the bass player.
VOICINGS = {
    "D":    "D2 F#3 A3 D4 E4",
    "D/F#": "F#2 A3 D4 E4 F#4",
    "D6":   "D2 F#3 B3 E4 A4",
    "DM":   "D2 A3 C#4 E4 F#4",
    "Em":   "E2 G3 B3 D4 F#4",
    "A":    "A1 G3 B3 C#4 E4",
    "Asus": "A1 G3 B3 D4 E4",
    "Bm":   "B1 F#3 A3 C#4 D4",
    "B7":   "B1 F#3 A3 C4 D#4",
    "G":    "G2 B3 D4 F#4 A4",
    "G6":   "G1 G3 B3 D4 E4",
    "F#m":  "F#2 A3 C#4 E4 F#4",
    "F#7":  "F#2 A#3 C#4 D4 E4",
    "F#sus":"F#2 B3 C#4 E4 F#4",
    "E7":   "E2 G#3 B3 D4 F#4",
    "C":    "C2 G3 B3 D4 E4",
    "C7":   "C2 G3 Bb3 D4 E4",
    "F":    "F2 A3 C4 E4 G4",
    "F6":   "F2 A3 C4 D4 G4",
    "F/A":  "A1 A3 C4 E4 F4",
    "Bb":   "Bb1 F3 A3 C4 D4",
    "Bbm":  "Bb1 F3 Ab3 Db4 Eb4",
    "Gm":   "G1 G3 Bb3 D4 F4",
    "G7":   "G1 G3 B3 D4 F4",
    "Cm":   "C2 Bb3 D4 Eb4 G4",
    "Am":   "A1 G3 A3 C4 E4",
    "A7":   "A1 G3 Bb3 C#4 E4",
    "Dm":   "D2 F3 A3 C4 E4",
    "Dm6":  "D2 F3 A3 B3 E4",
    "D7":   "D2 F#3 A3 C4 E4",
    "Dm/A": "A1 F3 A3 C4 D4",
    "Esus": "E2 G3 A3 B3 D4",
    "Eb":   "Eb2 G3 Bb3 D4 F4",
    "Dsus": "D2 G3 A3 C4 E4",
    "D5":   "D2 A2 D3 A3 E4",
    "C5":   "C2 G2 D3 G3 E4",
    "Bb5":  "Bb1 F3 Bb3 C4 D4",
    "G5":   "G1 D3 A3 B3 E4",
    "A5":   "A1 E3 G3 A3 D4",
    "F5":   "F1 C3 F3 A3 E4",
}
CHORD = {name: [midi(k) for k in ks.split()] for name,ks in VOICINGS.items()}


class Score:
    def __init__(self, name, bpm, progression, swing=0):
        self.name, self.beat = name, 60 / bpm
        self.chords = [CHORD[k] for k in progression.split()]
        self.bars = len(self.chords)
        self.sw = swing
        self.seconds = self.bars * 4 * self.beat
        self.dry = np.zeros((round(self.seconds * RATE), 2), np.float32)
        self.space = np.zeros_like(self.dry)
        self.echo = np.zeros_like(self.dry)
        self.g = rng(name)

    def offset(self, beat):
        swing = self.sw * (1 - abs((beat % 1)-.5)*2)
        return (beat + swing) * self.beat

    def put(self, wave, when, vol, pan, verb, dub):
        place(self.dry, wave, when, vol, pan)
        if verb:
            place(self.space, wave, when, vol * verb, pan)
        if dub:
            place(self.echo, wave, when, vol * dub, pan)

    def note(self, inst, beat, pitch, length, vol, pan=0, verb=.25, dub=0, loose=.008, accent=1):
        length_ms = round(200*(self.offset(beat+length)-self.offset(beat))) * 5
        x = voice(inst, midi(pitch), length_ms, accent)
        when = self.offset(beat) + self.g.uniform(-loose, loose)
        self.put(x, when, vol * self.g.uniform(.93,1.07), pan, verb, dub)

    def hit(self, inst, beat, vol, pan=0, verb=.1, loose=.007):
        x = drum(inst, self.g.integers(5))
        self.put(x, self.offset(beat) + self.g.uniform(-loose,loose), vol, pan, verb, 0)

    def chord(self, inst, beat, ks, length, vol, pan=0, verb=.25, dub=0, strum=.011, width=.20):
        for i,p in enumerate(ks):
            dt = (i - (len(ks)-1)*.5)
            self.note(inst, beat + i*strum, p, length, vol, pan+dt*width, verb, dub)

    def line(self, inst, bar, line, vol, pan=0, verb=.25, dub=0, legato=.93, transpose=0):
        """One bar between vertical bars. '-' ties a note. '.' is a rest."""
        parts = [b.split() for b in line.split("|") if b.strip()]
        events = []
        for measure, notes in enumerate(parts):
            assert len(notes) in (4, 8, 12, 16), (measure+bar, notes)
            step = 4.0 / len(notes)
            for i,n in enumerate(notes):
                if n == "-":
                    events[-1][1] += step
                elif n != ".":
                    accent = 1.21 if n.startswith("!") else (.71 if n.startswith("~") else 1.0)
                    events.append([(bar+measure)*4+i*step, step, midi(n.strip("!~")) + transpose, accent])
        for b,d,p,a in events:
            self.note(inst,b,p,d*legato,vol*a,pan,verb,dub,.011,2 if a>1 else 1)

    def weather(self, lo, hi, vol, mode=1):
        # Smoothly splice independently panned air into a periodic texture.
        size = len(self.dry)
        t = timeline(self.seconds)
        for channel in range(2):
            w = noise(timeline(self.seconds+2), self.g,lo,hi)
            cross = smooth(t[:RATE*2],2)
            w[:RATE*2] = w[:RATE*2] * cross + w[size:] * (1-cross)
            wind = .8 + .2 * sin(mode*TAU*t/self.seconds + channel)
            wind *= 1 + .18 * sin((mode+5)*TAU*t/self.seconds - channel)
            self.dry[:,channel] += vol * w[:size] * wind

    def master(self, lufs=-19.0, decay=1.85):
        mix = self.dry
        mix += delay(self.echo, self.beat)
        mix += room(self.space, decay, seed=self.name)
        # Start the bus filter in the same state as on the previous lap.
        warmup = RATE // 3
        mix = filt(np.concatenate((mix[-warmup:], mix)), 32, 16200)[warmup:]
        # Light, linked compression. Periodic edges protect the loop seam.
        rms = np.mean(mix.reshape(-1,2)**2, axis=1)
        avg = ndimage.uniform_filter1d(rms, round(.25*RATE), mode="wrap")
        ref = max(np.mean(avg), .00001)
        mix *= ((ref*1.6 + avg) / (ref*2.6))[:,None] ** -.22
        # EBU R128 K weighting at 44.1kHz. This is an ungated musical target.
        level = signal.lfilter([1.53084123005,-2.65097999515,1.16907907992],
                               [1,-1.66365511325,.71259542807],mix,axis=0)
        level = signal.lfilter([1,-2,1],[1,-1.98916967363,.98919903579],level,axis=0)
        measured = -0.691 + 10 * np.log10(np.mean(np.sum(level**2,axis=1)))
        mix *= db(lufs - measured)
        out = np.tanh(mix * 1.34) / 1.34
        # Mask the Vorbis terminal MDCT overlap without moving a beat.
        fade = smooth(np.arange(144, dtype=np.float32), 143)[:,None]
        out[:144] *= fade
        out[-144:] *= fade[::-1]
        assert np.isfinite(out).all()
        print(f"{self.name:>8}  {self.bars:>2} bars  {self.seconds:>6.2f}s  "
              f"rms {20*np.log10(np.sqrt(np.mean(out**2))):.1f}  "
              f"peak {20*np.log10(np.max(np.abs(out))):.1f} dBFS", flush=True)
        encode(out, OUT / "music" / (self.name + ".ogg"))
        voice.cache_clear()


def kit(s, bar, strength=1., mode="light"):
    b = bar * 4
    def hit(inst, pos, amp, pan=0, verb=.12):
        s.hit(inst,b+pos,amp*strength,pan,verb)
    if mode in ("light","swing","cruise"):
        hit("kick",0,.64)
        hit("kick",2 if mode=="swing" else 2.5,.53)
        if bar % 4 == 2 and mode != "swing":
            hit("kick",1.5,.35)
        for j in [1,3]:
            hit("rim",j,.29,-.16)
            hit("brush",j-.12,.205,.17)
        if mode == "cruise" or bar % 4 == 3:
            hit("conga",1.5,.21,-.37)
            hit("conga",3.5,.15,.33)
        for j in range(8):
            if mode=="swing":
                if j % 4 == 1:
                    continue
                hit("brush" if j%2==0 else "hat",j*.5,.21 if j%2==0 else .096,.31)
            else:
                hit("shaker" if j%2 else "hat",j*.5,.105 if j%2==0 else .16,.32)
        if bar%8 == 7:
            hit("openhat",3.5,.135,.32)
            hit("rim",3.75,.16,-.18)
    elif mode in ("battle","boss"):
        hard = mode == "boss"
        kick = [0,.75,1.5,2.5] if bar%2==0 else [0,.5,1.5,2.25,3.5]
        for j in kick:
            hit("kick",j,1.04 if j==0 else .76)
        for j in (1,3):
            hit("snare",j,.84,-.04,.24)
            hit("tom",j,.43,.32,.27)
        for j in range(16 if hard else 8):
            hit("hat" if j%4!=3 else "shaker", j*(.25 if hard else .5), .17 if j%2==0 else .10, .37)
        if hard:
            for j in [0,.75,2,2.5,3.5]:
                hit("low",j,.95,-.16,.41)
            hit("tom",1.75,.49,-.52,.30)
            hit("openhat",2.5,.24,.41)
        if bar%4==3:
            for j in [2.75,3.25,3.5,3.75]:
                hit("tom",j,.39 + .2*(j-2.75),.61-(j-2.75),.29)
        if bar%4==0:
            hit("crash",0,.28,.33,.21)
    elif mode == "slow":
        hit("kick",.0,.64)
        hit("rim",2,.27,-.11)
        hit("brush",2,.20,.18,.33)
        for j in (0,.5,1.5,2.5,3.5):
            hit("shaker",j,.14,.34)
        if bar%2:
            hit("kick",1.5,.40)
            hit("conga",3.5,.20,-.37)


def theme():
    s = Score("title", 84,
              "D G Bm Asus D/F# G Em A  DM G F#m Bm G D/F# Em A "
              "C G Bm F#7 Em D/F# G A", .036)
    for i,(root,*v) in enumerate(s.chords):
        b = i*4
        s.chord("pad",b-.2,v,4.07,.073,0,.33)
        s.chord("keys",b,v,2.57,.209,-.23,.28)
        for j,n in enumerate((0,2,3,1) if i%2 else (1,3,2,0)):
            s.note("pluck",b+.48+j,v[n],.72,.166,.42,.26,.14)
        if i>=4:
            s.note("bass",b,root,2.8,.56)
            s.note("bass",b+3,root + (7 if i%2 else 12),.72,.27)
            kit(s,i,.86 if i>=8 else .6,"slow")
        else:
            s.note("sub",b,root,3.7,.30)
        if i%8 == 0:
            s.hit("crash",b,.133,-.4,.51)
            for j in range(4):
                s.note("bell",b+j*.25,v[j]+12,.86,.081,.53,.50,.22)
    # The ship's call. Its fourth and rising second return at dinner service.
    a = """
        A4 - !D5 - E5 - F#5 - | A5 - - - F#5 E5 D5 - |
        . A4 B4 - D5 - F#5 - | E5 - - - . . A4 ~B4 |
        D5 - - F#5 A5 - C#6 - | B5 - - A5 F#5 - E5 - |
        G5 - E5 - B4 - D5 - | C#5 - - - . E5 C#5 .
    """
    s.line("pipe",0,a,.30,.08,.35,.19)
    s.line("shine",8,a,.32,-.02,.29,.24)
    s.line("wood",8,". D4 ~E4 F#4 | B3 . D4 . | . F#4 A4 . | D4 . B3 .",.15,.38,.33,.09)
    s.line("pipe",12,". A4 B4 D5 | A4 - . . | E4 G4 B4 . | . A4 - .",.205,.21,.32,.17)
    s.line("pipe",16,"""
        G5 - E5 D5 E5 - B4 - | . A4 B4 - D5 - F#5 - |
        A5 - - F#5 E5 - D5 - | C#5 - A#4 - F#4 - . . |
        G4 - B4 D5 E5 - G5 - | F#5 - D5 - A4 - - . |
        G4 A4 B4 - D5 - F#5 - | E5 - - - . D5 C#5 .
    """,.30,.08,.39,.14)
    s.weather(370,2160,.008,4)
    s.master(-18.7,2.35)


def base():
    s = Score("base", 104,
              "D6 D/F# G A Bm F#m Em A D6 G D/F# Bm Em E7 Asus A "
              "G F#m Em D Bm F#7 Bm A D6 D/F# G A Bm F#m Em A",.052)
    for i,(root,*v) in enumerate(s.chords):
        b=i*4
        kit(s,i,1.04 if i<16 or i>=24 else .66,"cruise")
        if i%4==0:
            s.hit("crash",b,.083,-.33)
        for j,(at,p,d) in enumerate(((0,root,1.24),(1.5,root+7,.47),(2,root+12,.79),
                                     (3.5,s.chords[(i+1)%s.bars][0]+1,.37))):
            s.note("bass",b+at,p,d,.55 if j==0 else .39)
        for j in [0,1.5,2.5,3.5] if i%2==0 else [.5,1.5,2,3.5]:
            s.chord("chop",b+j,v,.21,.161,-.32,.21,strum=.018,width=.08)
        if 12 <= i < 24:
            s.chord("pad",b-.20,v,4.0,.074,0,.28)
        for j in [0,.75,2] if i%2==0 else [.5,2.5]:
            s.note("wood",b+j,v[int(j*2+i)%4]+12,.44,.16,.48,.32,.13)
        if i%4==3:
            s.chord("keys",b+2,v,1.3,.18,.26,.22)
    refrain = """
        . A4 !D5 - E5 . F#5 - | A5 - E5 F#5 . D5 - . |
        G5 . F#5 E5 D5 - B4 . | . A4 C#5 - E5 - . . |
        F#5 - D5 - B4 . A4 . | . F#4 A4 C#5 E5 - . . |
        B4 ~A4 G4 . E4 G4 B4 D5 | C#5 - E5 - . A4 . .
    """
    s.line("pluck",0,refrain,.319,.10,.24,.12)
    s.line("pipe",8,"""
        F#5 - E5 D5 . B4 - . | A4 B4 D5 - . F#5 - . |
        E5 F#5 A5 - F#5 . E5 . | D5 - - - . A4 B4 . |
        G5 - F#5 E5 . B4 D5 . | B4 . G#4 - F#4 . E4 . |
        D4 - G4 A4 D5 - B4 - | . C#5 E5 - A5 - - .
    """,.29,.04,.22,.12)
    s.line("keys",16,"""
        D5 F#5 A5 . | C#5 E5 A5 . | G5 - F#5 E5 D5 B4 . . | A4 - D5 . |
        F#4 . A4 B4 D5 - - . | A#4 - C#5 - E5 . C#5 . |
        B4 A4 F#4 . . D5 . . | E5 - - - . A4 B4 C#5
    """,.345,.12,.27,.10)
    s.line("lead",24,refrain,.255,.06,.22,.080)
    s.weather(140,1200,.012,4)
    s.master(-19.3,1.37)


def dinner():
    # At the counter. Chorus A, chord solo, bridge, then a busier last sitting.
    s=Score("dinner",112,
            "F D7 Gm C7 F/A Dm Gm C7 F6 F/A Bb Bbm Am D7 Gm C7 "
            "Cm F Bb Bbm Am Dm G7 C7 F D7 Gm C7 F/A Dm Gm C7",.136)
    for i,(root,*v) in enumerate(s.chords):
        b=i*4
        kit(s,i,.87 if i<16 else 1.0,"swing")
        p=s.chords[(i+1)%s.bars][0]
        bass_notes = [root,v[0]-12,root+7,p+1 if p<root+7 else p-1]
        if i>=16:
            for j,note in enumerate(bass_notes):
                s.note("bass",b+j,note,.85,.65 if j%2==0 else .51)
        else:
            s.note("bass",b,root,1.51,.63)
            s.note("bass",b+2,root+7,1.21,.56)
            if i%2==1:
                s.note("bass",b+3.5,bass_notes[-1],.35,.43)
        notes = ((0,.81),(1.5,.43),(2.5,.98)) if i%2==0 else ((.5,.46),(1,.86),(3,.31))
        for at, duration in notes:
            s.chord("keys",b+at,v,duration,.169,-.21,.16,strum=.008,width=.11)
        for j in [1,3]:
            s.chord("chop",b+j+.039,v[1:],.13,.116,.40,.11,strum=.015,width=.08)
        if i%8==0:
            s.hit("crash",b,.086,-.31)
        if i%4==3:
            for j in [1,1.5,2.5,3.5]:
                s.hit("conga",b+j,.14+.029*j,-.38,.22)
    tune = """
       . A4 !D5 E5 F5 - A5 . | F#5 A5 . C6 A5 - F#5 . |
       G5 - F5 D5 Bb4 . G4 . | . C5 ~D5 E5 G5 - E5 . |
       A5 - F5 E5 . C5 A4 C5 | D5 . F5 E5 D5 - A4 . |
       G4 Bb4 D5 - F5 . D5 . | E5 G5 E5 . C5 - . .
    """
    s.line("wood",0,tune,.435,.15,.24,.078)
    s.line("pluck",4,". F4 . C4 | . D4 F4 A4 | Bb4 . G4 D4 | E4 - . .",.23,-.1,.25,.11)
    s.line("keys",8,"""
       C5 A4 C5 D5 F5 . G5 A5 | C6 A5 G5 . F5 E5 C5 A4 |
       F4 A4 Bb4 C5 D5 F5 . A5 | Ab5 . F5 Db5 Bb4 . Ab4 . |
       . A4 C5 E5 G5 . C6 . | . A5 F#5 D5 A4 . C5 D5 |
       Bb4 D5 F5 . G5 . F5 . | E5 - - . . C5 D5 E5
    """,.355,.08,.25,.073)
    s.line("pipe",16,"""
       G5 - Eb5 - . D5 C5 . | F5 - E5 C5 . A4 C5 . |
       F5 - D5 C5 Bb4 . A4 . | Ab4 - F4 . . Bb4 Db5 Eb5 |
       E5 . C5 . A4 C5 E5 G5 | A5 - F5 - D5 . E5 F5 |
       B4 D5 F5 G5 . F5 D5 . | C5 - . . . C5 ~D5 E5
    """,.286,.08,.26,.071)
    s.line("wood",24,tune,.39,.13,.2,.083)
    s.line("pluck",24,tune,.23,-.11,.2,0,transpose=-12)
    # Quiet cutlery and pan hiss behind the quartet.
    s.weather(370,1640,.011,8)
    s.weather(2100,7600,.0032,5)
    for i in range(21):
        p = s.g.uniform(-.8,.8)
        at = s.g.uniform(0,s.bars*4)
        for j in range(2):
            s.note("wood",at+.11*j,s.g.integers(87,98),.11,.024,p,.33)
    s.master(-18.9,1.14)


CAVE = "D5 C5 G5 Dm D5 F5 C5 A5 Dm Dm C5 G5 D5 F5 G5 A5 Dm C5 G5 D5 F5 C5 A5 A5 D5 Dm F5 C5 D5 C5 G5 A5"
CAVE_CALL = """
    A4 - D5 - . E5 F5 - | G5 - - - . E5 D5 . |
    B4 - . G4 A4 - B4 . | A4 - - - . . D4 . |
    A4 - D5 - E5 - A5 - | G5 - ~E5 - F5 - C5 . |
    E5 - G5 - C5 - E5 - | D5 - - - . . . E5
"""


def cave(name):
    """Four arrangements on one clock, with the same harmonic changes."""
    s = Score(name, 96, CAVE)
    dark = name=="depths"
    action = name in ("battle","boss")
    hard = name=="boss"
    for i,(root,*v) in enumerate(s.chords):
        b=i*4
        s.chord("pad",b-.21,v,4.18,.111 if not action else .092,0,.50)
        if not action:
            s.note("sub",b, root,3.8,.32 if dark else .265,0,.16)
            if i%4==0:
                s.hit("gong" if dark else "low",b,.21,-.21,.55)
            if dark:
                s.note("cello",b+.18,v[1]-12,3.57,.12,.21,.56)
                s.note("bell",b+2.5,v[1],1.1,.116,-.41,.44,.38)
                if i%4 in (2,3):
                    s.hit("kick",b,.46)
                    s.hit("kick",b+.60,.28)
                    s.hit("low",b+2,.27,.21,.5)
                if i % 8 == 7:
                    s.hit("crash",b+3,.12,-.45,.36)
            else:
                for j,n in enumerate((0,1,3,2) if i%2==0 else (0,3,1,2)):
                    s.note("pluck",b+j+.5,v[n],.73,.164,-.29,.34,.19)
                s.note("keys",b,v[1],2.31,.186,.36,.36)
                if i%8<6:
                    kit(s,i,.48,"slow")
                if i%4 in (0,1):
                    s.hit("conga",b+1.5,.147,.41,.72)
                    s.hit("conga",b+3.5,.122,-.38,.82)
        else:
            kit(s,i,.97 if hard else .91,name)
            if i%8==0:
                s.hit("gong",b,.76,-.16,.45)
            # Galloping sixteenths over the exploration downbeat.
            for j in range(16):
                accent = j in (0,3,6,8,11,14)
                if not accent and not hard and j in (1,5,9,13):
                    continue
                pitch = root + (12 if root < 32 else 0) + (7 if j in (3,11) else 0)
                amp = .46 if hard else .327
                s.note("drive",b+j*.25,pitch,.205 if accent else .128,
                       amp if accent else amp*.71, -.31 if j%2 else .03,.16)
                if hard and j%4==2:
                    s.hit("snare", b+j*.25, .56, .12, .17)
                elif not hard and j in (5,13):
                    s.hit("tom", b+j*.25,.31, .27,.24)
            for j in [0,1.5,2,3.5] if hard else [0,1.5,2.5]:
                s.hit("low",b+j,.67,-.27,.31)
            if hard:
                for j in [0,.75,1,1.75,2,2.25,3,3.25]:
                    s.hit("kick",b+j,.71,.09)
                    s.hit("crash" if j==0 else "openhat", b+j, .132,.40,.28)
            if i%4==3:
                t = timeline(.52)
                rev = noise(t,s.g,800,8900)*smooth(t,.49)*smooth(.52-t,.031)
                s.put(rev,s.offset(b+4)-.52,.097,.26,.28,.0)
            for j,n in enumerate((0,1,2,3,1,2,1,3)):
                if hard:
                    s.note("pluck",b+j*.5,v[n]+12,.265,.255,.25,.25,.11)
                else:
                    s.note("keys",b+j*.5,v[n],.23,.216,.32,.14)
                pitch = root + (12 if j in (3,6) else 0)
                s.note("growl" if hard else "sub",b+j*.5,pitch,.31,.41 if hard else .55,0,.078)
                if hard and j in (0,3,5):
                    s.note("growl",b+j*.5+.25,root+7,.14,.34,-.17,.13)
            for j in (0,.75,1.5,2.5,3):
                s.chord("brass" if hard else "chop", b+j,[v[0],v[2]],.15 if j!=3 else .39,
                        .21 if hard else .28,-.27,.21,strum=.006,width=.17)
            if hard:
                s.note("cello",b,v[2],3.44,.137,.31,.42)
    if action:
        solo = "brass" if hard else "reed"
        s.line(solo,0,CAVE_CALL,.47 if hard else .315,-.06,.28,.16,transpose=-12 if hard else 0)
        s.line(solo,8,"""
            D5 . F5 G5 A5 - C6 - | A5 . F5 - D5 - - . |
            C5 D5 E5 . G5 - E5 . | G4 A4 B4 . D5 - E5 . |
            A4 - !D5 - E5 . A5 - | F5 - - G5 A5 . E5 . |
            G5 - D5 - B4 . G4 . | A4 - . A4 C5 - E5 -
        """,.46 if hard else .29,.06,.29,.13,transpose=-12 if hard else 0)
        s.line("cello",16,"""
            A3 - D4 E4 | G4 . E4 D4 | B3 G3 D4 - | A3 - D3 . |
            C4 - F4 - | E4 D4 C4 G3 | A3 E4 G4 - | A4 - - .
        """,.33,.05,.32,.12)
        s.line("reed",24,CAVE_CALL,.34,-.1,.29,.14)
    else:
        if dark:
            for i in (0,16):
                s.line("pipe",i,"""
                    A3 - . D4 | E4 - . D4 | G3 . A3 B3 | A3 - - . |
                    . D4 . E4 | G4 - - . | . C4 . . | A3 - . .
                """,.105,.05,.62,.22)
            s.line("shine",8,"""
                . . A4 . | . F4 . D4 | E4 - . . | . . G4 . |
                D5 . . A4 | . . F4 . | G4 . B4 . | . A4 - .
            """,.133,-.17,.52,.26)
        else:
            s.line("bell",0,CAVE_CALL,.175,.11,.48,.28)
            s.line("pipe",8,"""
                . A4 - D5 | F5 - - . | E5 - D5 . | . B4 . G4 |
                A4 - E5 . | F5 . A5 . | G5 . D5 . | E5 - . .
            """,.156,.11,.43,.2)
            s.line("wood",16,"""
                . D5 A4 . | C5 E5 . G4 | . G4 A4 B4 | E4 D4 . A4 |
                . F4 E4 C4 | . C4 D4 G4 | A4 E5 . G4 | . A4 - .
            """,.20,-.08,.47,.29)
            s.line("shine",24,CAVE_CALL,.159,.07,.48,.25)
        # Curiously resonant mineral drops, free of the meter.
        for i in range(48 if dark else 29):
            t = timeline(.23)
            f = s.g.uniform(580,1480)
            drop = sin(sweep(t, f*.73, f*1.2, .018)) * exp(-t/.032) * smooth(t,.001)
            s.put(drop, s.g.uniform(0,s.seconds),s.g.uniform(.028,.078),s.g.uniform(-.8,.8),.78,.13)
        s.weather(57,470,.028,8)
        s.weather(950,2900,.006,5)
    s.master({"dive":-21.5,"depths":-22.6,"battle":-18.4,"boss":-17.4}[name],1.79 if action else 3.15)


def intro():
    s=Score("intro",72,"Bm G F#sus F#7 Bm D/F# G Em Bm G F#sus F#7")
    for i,(root,*v) in enumerate(s.chords):
        b=i*4
        s.chord("pad",b-.17,v,4.24,.107,0,.44)
        s.note("cello",b,root+12,3.68,.181,.24,.35)
        s.note("sub",b,root,3.5,.30)
        s.hit("low",b,.57,-.16,.52)
        if i%4 in (1,3):
            s.hit("low",b+1.5,.36,.25,.49)
            s.hit("tom",b+3.5,.27,-.22,.42)
        if i%4==0:
            s.hit("crash",b,.19,.27,.44)
            s.hit("gong",b,.27,-.17,.53)
        if i>=4:
            for j in range(8):
                if j in (1,4,7):
                    s.note("wood",b+.5*j,v[1],.22,.19,-.43,.42,.26)
                s.note("keys",b+.5*j,v[(i+j)%4],.42,.114,.37,.28,.18)
    s.line("bell",0,"""
        A4 D5 E5 F#5 | . F#5 D5 B4 | C#5 . B4 . | A#4 - . . |
        B4 . D5 F#5 | A5 . E5 . | G5 - D5 . | E5 - . . |
        F#5 - A5 . | G5 - D5 . | . C#5 B4 . | A#4 - - .
    """,.20,-.08,.57,.28)
    # Fragment of a distress call, and starboard engine losing pressure.
    for b in (1.25,1.5,1.75,2.4,2.9,3.4,4.0,4.25,4.5):
        s.note("shine",b,83,.089 if b<2 or b>=4 else .24,.074,.43,.42,.23)
    s.weather(39,155,.027,6)
    s.weather(580,3400,.009,9)
    s.master(-19.8,2.67)


def space():
    s=Score("space",66,"DM C G Asus Bm Em G A DM C Em Bm G F#m Em Asus")
    for i,(root,*v) in enumerate(s.chords):
        b=i*4
        s.chord("pad",b-.53,v,4.37,.16,0,.60)
        s.note("sub",b,root,3.76,.245,0,.22)
        s.chord("keys",b+.25,v,2.9,.12,-.07,.47,.18,strum=.29)
        for j in range(5):
            s.note("shine",b+.5+j*.31,v[(j+i)%4]+12,.82,.084,
                   -.54 + j*.24,.66,.24)
        if i%4==0:
            s.hit("gong",b,.21,-.44,.59)
    s.line("pipe",0,"""
        A4 - D5 . | E5 - - . | B4 D5 F#5 - | E5 - . . |
        D5 - - F#5 | G5 - E5 . | D5 - B4 G4 | A4 - - . |
        F#4 . A4 D5 | E5 - G5 - | F#5 . B4 . | D5 - - . |
        A5 - F#5 . | E5 - C#5 . | B4 D5 G4 . | A4 - - .
    """,.129,.1,.58,.31)
    s.weather(50,260,.017,4)
    s.master(-21.4,3.7)


def credits():
    s=Score("credits",100,"D G Bm A D/F# G Em A Bm F#m G D/F# G D/F# Em A "
                          "DM G Bm A D/F# G Em A",.028)
    for i,(root,*v) in enumerate(s.chords):
        b=i*4
        kit(s,i,1.12,"cruise")
        for j in [1,3]:
            s.hit("snare",b+j,.36,-.08,.26)
        if i%4==0:
            s.hit("crash",b,.182,.27,.31)
        s.chord("pad",b-.17,v,4.15,.112,0,.35)
        s.note("bass",b,root,1.75,.74)
        s.note("bass",b+2,root+7,1.21,.63)
        s.note("bass",b+3.5,root+12,.45,.46)
        s.chord("keys",b,v,1.67,.165,-.17,.23)
        s.chord("keys",b+2.5,v[1:],.75,.144,-.19,.27)
        for j,n in enumerate([1,2,3,2,1,0,2,3]):
            s.note("pluck",b+j*.5,v[n]+(12 if i>=16 and j%4==1 else 0),.74,.175,.38,.28,.094)
        if i>=8:
            s.note("cello",b,v[0],3.64,.11,-.27,.28)
    reprise = """
        A4 - !D5 - E5 - F#5 - | A5 - - F#5 E5 - D5 - |
        . A4 B4 - D5 - F#5 - | E5 - - - . A4 B4 C#5 |
        D5 - F#5 - A5 - C#6 - | B5 - - A5 F#5 - E5 - |
        G5 - E5 - B4 - D5 - | C#5 - - - E5 . C#5 .
    """
    s.line("lead",0,reprise,.32,.06,.33,.13)
    s.line("bell",0,reprise,.175,-.16,.41,.15,transpose=-12)
    s.line("pipe",8,"""
        D5 - F#5 - A5 . B5 . | C#6 - - A5 F#5 - E5 - |
        G5 - B5 - A5 - D5 . | E5 F#5 A5 - D5 - . . |
        G4 A4 B4 - D5 - F#5 - | A5 - - E5 F#5 - D5 . |
        E5 - G5 - B5 - G5 . | E5 - C#5 D5 E5 - - .
    """,.39,.06,.32,.13)
    s.line("lead",16,reprise,.30,.04,.31,.14)
    s.line("cello",16,reprise,.243,-.16,.32,.13,transpose=-12)
    s.master(-17.9,2.05)


if __name__=="__main__":
    scores = {"title": theme, "base": base, "dinner": dinner, "intro": intro,
              "credits": credits,"space": space,"dive":cave,"depths":cave,"battle":cave,"boss":cave}
    for name in sys.argv[1:] or scores:
        scores[name](name) if scores[name] is cave else scores[name]()
