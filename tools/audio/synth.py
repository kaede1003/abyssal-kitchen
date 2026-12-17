"""Original instruments and rendering desk for Abyssal Kitchen. No samples."""
import math
import subprocess
import zlib
from functools import lru_cache
from pathlib import Path

import numpy as np
from numpy import sin, exp, pi, sqrt
from scipy import signal

RATE = 44100
TAU = 2 * pi
OUT = Path(__file__).resolve().parents[2] / "game/audio"


def rng(name):
    # Don't inherit a process-specific Python hash in the score.
    return np.random.default_rng(zlib.crc32(str(name).encode()))


def timeline(seconds):
    return np.arange(round(seconds * RATE), dtype=np.float32) / RATE


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def db(level):
    return 10 ** (level / 20)


def smooth(t, duration):
    x = np.clip(t / duration, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def gate(t, attack, duration, release):
    return smooth(t, attack) * smooth(duration + release - t, release)


def sweep(t, start, end, speed):
    """Phase for a pitch slide that settles exponentially."""
    return TAU * (t * end + (start - end) * speed * (1 - exp(-t / speed)))


def filt(x, lo=0, hi=0, order=2):
    if hi and lo:
        freq, kind = (lo, hi), "bandpass"
    elif hi:
        freq, kind = hi, "lowpass"
    elif lo:
        freq, kind = lo, "highpass"
    else:
        return x
    sos = signal.butter(order, freq, kind, fs=RATE, output="sos")
    return signal.sosfilt(sos, x, axis=0).astype(np.float32)


def noise(t, seed, lo=0, hi=0):
    x = filt(seed.standard_normal(len(t), dtype=np.float32), lo, hi)
    return x / max(np.std(x), .00001)


def pan_law(pan):
    angle = (1 + pan) * pi / 4
    return math.cos(angle), math.sin(angle)


def place(track, wave, offset, gain=1, pan=0):
    """Place a mono source on a stereo circular tape, retaining its entire decay."""
    i = round(offset * RATE) % len(track)
    left, right = pan_law(pan)
    while len(wave):
        count = min(len(wave), len(track) - i)
        track[i:i+count, 0] += wave[:count] * (left * gain)
        track[i:i+count, 1] += wave[:count] * (right * gain)
        wave, i = wave[count:], 0


def room(mix, decay=1.8, width=.66, pre=.018, seed=109):
    """Stereo room IR: early returns and frequency-dependent diffusion."""
    g = rng(seed)
    t = timeline(decay)
    out = np.zeros_like(mix)
    for channel in (0, 1):
        ir = np.zeros(len(t), dtype=np.float32)
        for lo, hi, gain, rt60 in ((120, 850, .27, 1), (850, 3500, .32, .76), (3500, 8500, .19, .50)):
            ir += noise(t, g, lo, hi) * gain * exp(-6.91 * t / (rt60 * decay))
        ir *= smooth(t, .025)
        ir /= np.linalg.norm(ir)
        for i, gain in enumerate((.48, -.36, .25, -.18, .11, -.09)):
            ir[round((.003 + i * .008 + g.uniform(0, .006)) * RATE)] += gain
        direct = mix[:, channel]
        send = direct * width + mix[:, 1-channel] * (1-width)
        y = signal.oaconvolve(send, ir) / np.linalg.norm(ir)
        y = np.roll(y, round(pre * RATE))
        out[:, channel] = y[:len(mix)]
        if len(y) > len(mix):
            out[:len(y)-len(mix), channel] += y[len(mix):]
    return out


def delay(mix, beat):
    """Alternating, progressively darker taps, at dotted eighths."""
    y = filt(mix, 240, 5600)
    out = np.zeros_like(mix)
    for i, gain in enumerate((.85, .45, .20, .10)):
        out += np.roll(y[:, ::-1], round((i+1) * beat * .75 * RATE), axis=0) * gain
        y = filt(y[:, ::-1], 0, 4000 - i*500)
    return out


def brass(t, p, velocity):
    # A little formant bloom as the section attacks.
    shape = .6 + velocity * smooth(t, .100)
    tone = .84 * sin(p) + .41 * sin(2*p) + .34 * sin(3*p) + .19 * sin(4*p)
    tone += .22 * sin(p * .994) + .19 * sin(p * 2.011)
    return np.tanh(tone * shape) + .14 * sin(p * 5.022 - .2) * shape


@lru_cache(maxsize=512)
def voice(inst, midi, hold, accent=1):
    """Note library. Hold is in milliseconds, and pitch is fractional MIDI."""
    g = rng((inst, midi, accent))
    f = hz(midi)
    v = .67 + .16 * accent
    sustain = hold * .001
    attack, release = {
        "pad": (.42, 1.36), "cello": (.13, .47), "brass": (.035, .21),
        "pipe": (.031, .13), "lead": (.015, .18), "shine": (.01, .39),
        "drive": (.002, .041), "reed": (.011,.14), "sub": (.011, .083), "growl": (.006, .083), "bass": (.004, .11),
        "keys": (.004, .26), "bell": (.002, .71), "pluck": (.0016, .32),
        "wood": (.002, .16), "chop": (.002, .062),
    }[inst]
    t = timeline(sustain + release)
    a = TAU * f * t
    # Late vibrato has variable period and avoids oscillator-perfect attacks.
    wobble = sin(TAU * g.uniform(4.6, 5.5) * t + g.uniform(-.7, .7))
    p = a + .00063 * f * wobble * smooth(t, .46)
    if inst == "pad":
        x = np.zeros_like(t)
        for n, ratio in enumerate((.995, .998, 1.0, 1.004, 1.007)):
            d = a * ratio + .42*sin(t * (1.1 + .34*n)) + g.uniform(0, TAU)
            x += (.36 + .051 * sin(t * (2.4 + n * .25))) * (
                sin(d) + .40*sin(2*d) + .22*sin(3*d) + .12*sin(4*d) + .063*sin(6*d))
        x += .13 * sin(p * .501 + sin(t * 1.31))
        x = filt(x, 65, 2400)
    elif inst == "cello":
        x = np.zeros_like(t)
        p = p + wobble * .0024 * f * smooth(t, .31)
        for n in range(1, 13):
            weight = (1 + .32 * sin(n * 4.7)) / n**1.16
            x += weight * (sin(n * p) + .51*sin(n * (p*.996 + .3)) + .44*sin(n*p*1.003))
        x = filt(x, 80, 3300) + .036 * noise(t, g, 1300, 5100) * (.35 + exp(-t/.15))
    elif inst == "brass":
        x = brass(t, p + .50*exp(-t/.028), v)
    elif inst == "pipe":
        p = p + .002 * f * wobble * smooth(t, .35) + .38 * exp(-t/.04)
        air = noise(t, g, 1000, 4500)
        x = sin(p + .05 * air) + .23*sin(2*p) + .09*sin(3*p + .5) + .043*sin(p*4.01)
        x += .046*air * (1 + 1.6 * exp(-t/.09))
        x *= .88 + .06 * sin(t * 31.4) + .06 * sin(t * 4.2)
    elif inst == "lead":
        d = p + .72*exp(-t/.032) + .10 * sin(t*14)
        x = sin(d + .45 * v * sin(2*d)) + .21*sin(1.005*d) + .18*sin(2.002*d)
        x *= .79 + .21 * exp(-t/.42)
    elif inst == "shine":
        x = sin(p + .68*exp(-t/.21)*sin(p*3.01)) + .31*sin(1.004*p) + .21*sin(2*p)
        x *= .60*exp(-t/.35) + .40*exp(-t/1.9)
    elif inst == "drive":
        # A detuned, palm-muted string pair and a warm overdriven amplifier.
        u = p + .24 * exp(-t/.022)
        x = sin(u) + .78*sin(1.007*u+.17) + .62*sin(1.493*u+.08)
        x += (.53*sin(u*2.012) + .27*sin(u*3.001) + .13*sin(4.011*u)) * exp(-t/.071)
        x = np.tanh(2.65 * x * exp(-t/.27)) * exp(-t/.27)
        x = filt(x, 78, 3000) + .14*noise(t,g,200,2900)*exp(-t/.01)
    elif inst == "reed":
        u = p + .57 * exp(-t/.027) + wobble * .0012*f*smooth(t,.35)
        x = sin(u) + .53*sin(2.003*u) + .33*sin(2.996*u) + .19*sin(4.01*u)
        x += .21*sin(.992*u) + .18*sin(1.006*u)
        x = np.tanh(x * 1.1) * (.74 + .26*exp(-t/.115))
    elif inst == "sub":
        x = np.tanh(1.5 * sin(a + .21 * sin(a))) + .23*sin(a*1.998) + .085*sin(a*3.01)
    elif inst == "growl":
        # Moving FM index keeps the bass alive within a note.
        m = 1.2 * exp(-t / .085) + .32 + .19*sin(19*t)
        x = np.tanh(1.8*(sin(a + m*sin(2*a)) + .25*sin(a*2.013) + .22*sin(3*a)))
        x = filt(x, 34, 2600) + .60*sin(a)
    elif inst == "bass":
        p = a + .002 * f * (1 - exp(-t/.09))
        x = sin(p) * exp(-t / 1.4)
        for n in range(2, 9):
            x += 1.1 / n**1.42 * sin(p*n*sqrt(1 + .0001*n*n)) * exp(-t*n/1.8)
        x += (.11 * noise(t, g, 150, 1800) + .22*sin(2*pi*t*132)) * exp(-t/.032)
    elif inst == "keys":
        # The metal tine rings out above a muted, nearly sinusoidal body.
        index = (.78*v*exp(-t/.16) + .14*exp(-t/.9))
        x = sin(p + index*sin(2.004*p)) * exp(-t/2.7)
        x += .22*sin(2.005*p)*exp(-t/.85) + .13*sin(4.91*p)*exp(-t/.065)
        x += .06*noise(t, g, 900, 2600)*exp(-t/.022)
        x *= .93 + .07*sin(t*26)
    elif inst == "bell":
        x = np.zeros_like(t)
        for ratio, level, decay in ((1,1,1.07),(1.003,.34,.99),(2.01,.28,.39),
                                    (2.99,.16,.43),(4.24,.1,.17),(5.39,.07,.064)):
            if ratio * f < RATE * .42:
                x += sin(p*ratio)*level*exp(-t/decay)
    elif inst in ("pluck","chop"):
        # Plucked string, near-bridge contact and two resonances of a wooden body.
        x = np.zeros_like(t)
        pluck = g.uniform(.21, .33)
        for n in range(1, min(18, int(14000/f))):
            amp = (1.3 * sin(pi * n * pluck) / n**1.37)
            decay = 1.62 / (1 + .32*n + .045*n*n)
            if inst == "chop":
                decay *= .48
            x += amp * sin(p*n*sqrt(1 + .00016*n*n)) * exp(-t/decay)
        x += .15 * (sin(2*pi*184*t) + sin(2*pi*322*t)) * exp(-t/.035)
        x += .1 * noise(t, g, 700, 6400) * exp(-t/.009)
    elif inst == "wood":
        x = sin(a) * exp(-t/.195) + .36*sin(3.99*a)*exp(-t/.075) + .17*sin(a*8.21)*exp(-t/.026)
        x += .081 * noise(t, g, 180, 2800) * exp(-t/.019)
    return (x * gate(t, min(attack, sustain*.72), sustain, release)).astype(np.float32)


@lru_cache(maxsize=96)
def drum(kind, variation=0):
    g = rng((kind, variation))
    tm = {"kick": .48, "snare": .36, "rim": .2, "hat": .155, "openhat": .51, "shaker": .187,
          "brush": .39, "conga": .39, "low": .84, "tom": .47, "gong": 2.4, "crash": 1.86}
    t = timeline(tm[kind])
    pitch = g.uniform(.978, 1.022)
    if kind == "kick":
        p = sweep(t, 161, 49 * pitch, .032)
        x = (.98 * sin(p) + .12 * sin(2*p)) * exp(-t/.117)
        x += .20 * noise(t, g, 1500, 4500) * exp(-t/.005)
    elif kind == "snare":
        p = sweep(t, 293 * pitch, 168, .038)
        x = (.73 * sin(p) + .36*sin(p*1.41)) * exp(-t/.056)
        x += (.40 * noise(t, g, 760, 8000) + .29 * noise(t, g, 1700, 4300)) * exp(-t/.082)
    elif kind == "rim":
        x = (.75*sin(TAU*451*pitch*t) + .57*sin(TAU*872*pitch*t)) * exp(-t/.023)
        x += .38 * noise(t, g, 900, 4200) * exp(-t/.013)
    elif kind in ("hat","openhat","shaker","crash","brush"):
        width = {"hat": .027, "openhat": .107, "shaker": .040, "crash": .42, "brush": .09}[kind]
        lo, hi = (2300, 11900) if kind == "crash" else (5600, 15300)
        if kind == "brush":
            lo, hi = 660, 6700
        x = .5 * noise(t,g,lo,hi)
        if kind not in ("shaker", "brush"):
            metal = sum(sin(TAU*f*pitch*t) for f in (5911, 6763, 7531, 8349, 10651))
            x += .08 * metal
        attack = .021 if kind in ("shaker","brush") else .002
        x *= exp(-t/width) * smooth(t, attack)
    elif kind in ("tom", "low", "conga"):
        width = {"low":.199, "tom":.109, "conga":.092}[kind]
        f = {"low": 66, "tom": 111, "conga": 217}[kind] * pitch
        p = sweep(t, 1.68*f, f, .032)
        x = (sin(p) + .33*sin(1.506*p) + .19*sin(2.14*p)) * exp(-t/width)
        x += .34 * noise(t, g, 240, 3900) * exp(-t/.012)
    else:
        x = np.zeros_like(t)
        for ratio in (1, 1.004, 1.497, 2.88, 3.17, 4.62, 6.8, 9.1):
            x += .56/ratio**.6 * sin(TAU*121*pitch*ratio*t) * exp(-t/(1.28/ratio**.58))
        x += .20 * noise(t, g, 430, 2600) * exp(-t/.061)
    return (x * gate(t,.0007,t[-1]-.023,.023)).astype(np.float32)


def encode(mix, path):
    """Ship a seamless 44.1 kHz stereo Vorbis mix with a stable Ogg serial."""
    path.parent.mkdir(parents=True, exist_ok=True)
    args = ["ffmpeg", "-loglevel", "error", "-y", "-f","f32le","-ar",str(RATE),
            "-ac","2","-i","pipe:0","-c:a","libvorbis","-q:a","4.2",
            "-fflags","+bitexact","-flags:a","+bitexact",str(path)]
    subprocess.run(args, input=mix.astype("<f4").tobytes(), check=True)
