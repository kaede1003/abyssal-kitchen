"""Render one-shot UI, mechanical, culinary, creature and environmental cues."""
import sys

import numpy as np
from scipy import ndimage, signal
from scipy.io.wavfile import write

from synth import (RATE, OUT, TAU, db, drum, exp, filt, gate, noise, place,
                   rng, room, sin, smooth, sweep, timeline, voice)


class Sound:
    def __init__(self, name):
        self.name = name
        self.g = rng(name)
        self.mix = np.zeros((RATE*4,2),np.float32)
        self.length = 0

    def add(self, at, wave, gain=1., pan=0.):
        self.length = max(self.length, round(at*RATE) + len(wave))
        assert self.length <= len(self.mix), self.name
        place(self.mix,wave,at,gain,pan)

    def note(self, at, midi, gain, ms=140, pan=0, instrument="bell"):
        self.add(at, voice(instrument,midi,ms),gain,pan)

    def tone(self, at, f, decay, gain, pan=0., bend=1., attack=.001, bright=.0):
        t = timeline(decay*5 + attack)
        p = sweep(t, f*bend, f, decay*.45)
        y = (sin(p) + bright * (sin(2.016*p) + .48*sin(3.01*p)))
        self.add(at,y * gate(t,attack,t[-1]*.87,t[-1]*.13) * exp(-t/decay),gain,pan)

    def air(self, at, lo, hi, decay, gain, attack=.001, pan=0., trem=0.):
        t = timeline(decay*5+attack)
        x = noise(t,self.g,lo,hi)
        env = smooth(t,attack) * exp(-np.maximum(t-attack,0)/decay)*smooth(t[-1]-t,decay*.77)
        if trem:
            env *= .64 + .36 * sin(t*TAU*trem)
        self.add(at,x*env,gain,pan)

    def click(self, at, f=610., gain=1., pan=0.):
        self.tone(at,f,.011,gain,pan,1.18,.0004,.13)
        self.air(at,1200,6600,.006,gain*.48,.0003,pan)

    def clink(self, at, f, gain, pan=0., decay=.094):
        # Inharmonic modes of a tine or struck ceramic.
        for ratio, vol, time in [(1,.78,1),(1.007,.43,.87),(2.27,.49,.52),(3.14,.33,.37),(4.78,.18,.18)]:
            if f*ratio < 14400:
                self.tone(at,f*ratio,decay*time,vol*gain,pan,1,.00043)
        self.air(at,1600,5400,.005,gain*.36,.00035,pan)

    def chips(self, at, count, dur, gain, f=480.):
        for _ in range(count):
            u = self.g.uniform
            offset = u(0,1)**1.4
            pan = u(-.66,.66)
            vol = u(.32,1.) * (1-.78*offset) * gain
            t = at + dur*offset
            self.click(t,f*u(.55,2.5),vol,pan)
            self.air(t,390,4400,u(.003,.016),vol*.61,.0006,pan)

    def drops(self, at,count,dur,vol,width=.55,base=700):
        for _ in range(count):
            u = self.g.uniform
            offset = u(0,1)
            gain = vol*u(.25,1)
            self.tone(at+offset*dur,base*u(.55,1.95),u(.013,.049),gain,u(-width,width),.46,.002,.083)

    def gliss(self, at, lo, hi, dur, gain, pan=0., rasp=.15):
        t = timeline(dur)
        factor = np.log(hi/lo)/dur
        p = TAU * lo * np.expm1(factor*t) / factor
        wave = sin(p) + rasp * sin(2*p+.54*sin(p*2)) + .11*sin(.995*p)
        self.add(at, wave * gate(t,dur*.12,dur*.6,dur*.4),gain,pan)

    def echo(self, dt, gain):
        frames = round(dt*RATE)
        self.mix[frames:,0] += self.mix[:-frames,1]*gain
        self.mix[frames:,1] += self.mix[:-frames,0]*gain
        self.length += frames

    def save(self, level, wet=.12, decay=.61):
        if wet:
            self.mix += room(self.mix,decay,pre=.012,seed=self.name)*wet
            self.length += round((decay+.014)*RATE)
        y = filt(self.mix[:min(self.length+441,len(self.mix))],38,15800)
        # Use the loudest 90 ms perceptually weighted window, not the reverb tail.
        z = signal.lfilter([1.53084123,-2.65097999,1.16907908],[1,-1.66365511,.71259543],y,axis=0)
        z = signal.lfilter([1,-2,1],[1,-1.98916967,.98919904],z,axis=0)
        power = np.sum(z*z,axis=1)
        peak = np.max(ndimage.uniform_filter1d(power,round(RATE*.09),mode="constant"))
        gain = db(level - (-.691+10*np.log10(peak)))
        y = np.tanh(y * gain * 1.25)/1.25
        assert np.isfinite(y).all()
        # Leave the attack directly on frame zero and trim inaudible tails only.
        end = np.flatnonzero(np.max(abs(y),axis=1)>db(-73))[-1]
        y = y[:end+350]
        y[-260:] *= np.linspace(1,0,260)[:,None]
        if np.all(y[:,0]==y[:,1]):
            y = y[:,0]*np.sqrt(2.)
        print(f"{self.name:>13}   {len(y)/RATE:.3f}s   "
              f"peak {20*np.log10(np.max(abs(y))):5.1f} dBFS    goal {level:.1f}",flush=True)
        path = OUT / "fx" / (self.name+".wav")
        path.parent.mkdir(parents=True,exist_ok=True)
        assert np.max(np.abs(y)) < 1
        write(path,RATE,np.round(32767*y).astype("<i2"))


def ui(name):
    s = Sound(name)
    if name=="click":
        s.click(0,429,.72)
        s.click(.023,870,.51)
        s.tone(.011,1234,.033,.24,0,.91)
        s.save(-22,.044,.24)
    if name=="back":
        s.click(0,390,.54)
        s.gliss(0,783,393,.104,.39)
        s.air(.014,720,2700,.027,.136)
        s.save(-22,.086,.30)
    if name=="select":
        s.tone(.0,1290,.012,.54,0,.89)
        s.click(0,546,.45)
        s.save(-28,0)
    if name=="type":
        s.click(0,1570,.68)
        s.air(.008,410,3190,.012,.22)
        s.save(-29,0)
    if name=="deny":
        for t in (0.,.102):
            s.tone(t,165,.043,.75,0,1.23,.003,.36)
            s.gliss(t,355,247,.077,.43,0,.38)
        s.save(-19.3,.07,.43)
    if name=="open":
        s.air(0,340,3700,.061,.18,.046)
        s.click(.011,344,.61)
        s.gliss(.012,320,663,.107,.39)
        s.clink(.112,986,.29,-.18,.046)
        s.save(-22,.093,.33)
    if name=="whoosh":
        s.air(0,90,690,.162,.37,.19,-.51)
        s.air(.067,550,4900,.095,.24,.17,.47)
        s.gliss(.01,89,275,.43,.26)
        s.save(-20.3,.18,.55)
    if name=="buy":
        s.click(0,433,.75)
        s.tone(.036,987.77,.079,.47,-.2,.99,.001,.11)
        s.clink(.116,1479.98,.36,.2,.129)
        s.save(-19.2,.14,.45)
    if name=="cash":
        s.click(.0,360,.45)
        s.clink(.023,1174.66,.61,-.16,.132)
        s.clink(.116,1567.98,.38,.16,.176)
        s.chips(.075,9,.128,.24,1684)
        s.save(-19.7,.106,.52)
    if name in ("upgrade","clue","achievement","win"):
        notes = {"upgrade":[62,69,74,76,78], "clue":[69,74,76,81],
                 "achievement":[69,74,78,81,86], "win":[62,66,69,74,76,78,81,86]}[name]
        step = {"upgrade":.074, "clue":.129, "achievement":.097,"win":.109}[name]
        for i,n in enumerate(notes):
            t = step*i
            s.note(t,n,.43,170,.16*(-1)**i,"shine")
            s.note(t,n-12,.41,240,0,"keys")
            if i in (0,len(notes)-1):
                s.note(t,n+12,.29,230,0,"bell")
        s.note(t,62,.47,390,-.24,"keys")
        s.note(t,69,.38,351,.24,"keys")
        if name=="upgrade":
            s.click(0,281,.52)
            s.chips(0,9,.12,.26,612)
        if name=="win":
            s.add(0,drum("low"),.57)
            s.add(t,drum("crash"),.24)
            s.add(t,drum("kick"),.43)
        if name=="clue":
            s.echo(.198,.23)
        s.save(-18.3 if name!="win" else -16.5,.25,.96)
    if name=="launch":
        s.click(0,258,.92)
        s.air(.061,48,241,.37,.41,.18,-.26)
        s.air(.159,136,1290,.38,.39,.311,.23,35)
        s.air(.34,750,7200,.25,.224,.242,-.34)
        s.gliss(.046,44,182,1.51,.55,0,.32)
        s.gliss(.096,86,558,1.66,.19,.17,.13)
        s.add(.415,drum("low"),.81)
        s.air(.47,37,172,.42,.64,.013)
        s.save(-16,.22,1.18)

    if name=="servo":
        # Ratchet, piston travel and the receiving latch.
        s.click(0,366,.56)
        s.tone(.013,137,.067,.61,0,1.49,.002,.28)
        s.air(.028,580,4890,.11,.165,.022,-.24)
        t = timeline(.67)
        hz = np.interp(t,[0,.09,.17,.41,.56,.67],[80,189,213,205,172,91])
        p = TAU * np.cumsum(hz) / RATE
        tone = sin(p) + .31*sin(3.06*p) + .18*sin(5.05*p) + .094*sin(8*p)
        tone += .38*noise(t,s.g,330,1470)
        tone *= (.76+.24*sin(.21*p)) * gate(t,.11,.38,.27)
        s.add(.006,tone,.25)
        for i in range(11):
            s.click(.071+i*.043,492+13*i,.12,(-.21 if i%2 else .21))
        s.tone(.584,93,.077,.76,0,1.44,.001,.31)
        s.air(.584,164,1910,.037,.38)
        s.clink(.616,620,.27,.27,.075)
        s.click(.668,450,.42,.15)
        s.save(-19.7,.14,.53)
    if name=="thruster":
        # Short lateral correction plume with a low oscillating turbine.
        s.click(0,363,.39)
        s.air(.006,66,521,.17,.52,.059,-.22,28)
        s.air(.043,279,2610,.13,.34,.076,.25)
        s.air(.052,1340,8500,.091,.193,.121,-.13,49)
        s.gliss(0,73,158,.38,.49,0,.25)
        s.gliss(.137,279,188,.416,.11,-.24,.13)
        s.save(-19.3,.158,.59)
    if name=="landing":
        # Hover falls off, two tracks touch independently, then the brakes vent.
        s.gliss(0,242,64,.844,.35,0,.13)
        s.air(.0,60,677,.17,.42,.122,.21,37)
        s.air(.016,470,3730,.179,.29,.221,-.24)
        s.air(.213,1460,6590,.099,.163,.094,.36)
        for at,pan in ((.461,-.34),(.572,.34)):
            s.tone(at,58,.116,.92,pan,2.36,.001,.36)
            s.air(at,61,663,.129,.52,.004,pan)
            s.chips(at,18,.376,.327,375)
            s.click(at+.074,288,.43,pan)
        s.clink(.717,418,.22,-.11,.14)
        s.air(.779,781,6300,.135,.177,.031,.23)
        s.save(-17.9,.207,.96)


def mine(name, key):
    s = Sound(name)
    u = s.g.uniform
    if key=="step":
        s.tone(0,u(98,147),.045,.31,0,1.50)
        s.air(.005,110,790,.027,.51,.005)
        s.air(.026,680,5100,.044,.176,.027)
        s.chips(.018,9,.095,.126)
        s.save(-25.7,.06,.27)
    elif key=="dig":
        f = u(147,184)
        for i in range(4):
            at = i*.032
            s.tone(at,f,.018,.44-.061*i,0,1.34,.001,.25)
            s.click(at,u(582,1140),.22)
            s.air(at,310,3120,.015,.22)
        s.clink(.003,u(824,1124),.15,-.15,.041)
        s.air(.018,1400,8300,.048,.111,.005,.08,48)
        s.gliss(.008,f*2.7,f*3.5,.138,.097,0,.21)
        s.chips(.011,15,.121,.176)
        s.save(-23.8,.091,.37)
    elif key=="break":
        s.tone(0,u(73,105),.081,.63,0,1.79,.001,.33)
        s.air(.0,81,700,.10,.52)
        s.air(.016,440,5400,.056,.35)
        s.chips(.008,26,.281,.355,401)
        s.chips(.087,13,.28,.159,1050)
        for at in (.056,.108,.155):
            s.tone(at,u(115,252),.047,.164,u(-.39,.39),1.24,.001,.29)
        s.save(-20.2,.147,.66)
    elif key=="pickup":
        s.tone(.0,783.99,.061,.37,-.11,.71,.002,.12)
        s.tone(.064,1174.66,.077,.35,.11,.82,.002,.10)
        s.air(.064,2100,6100,.027,.053)
        s.save(-21.3,.137,.46)
    elif key=="jump":
        s.air(0,219,1680,.104,.29,.044)
        s.gliss(0,148,402,.186,.44,0,.18)
        s.click(0,256,.26)
        s.save(-23.1,.14,.41)
    elif key=="rope":
        s.air(0,320,2860,.091,.19,.045,0,49)
        s.gliss(0,244,420,.197,.19,0,.29)
        for j in range(6):
            s.click(.031*j,576+26*j,.37*(1-.11*j))
        s.save(-24,.053,.37)
    elif key=="splash":
        s.air(0,231,1490,.113,.5,.013)
        s.air(.041,1110,8900,.103,.21,.036,-.26)
        s.air(.053,1570,7900,.129,.20,.039,.26)
        s.drops(.011,39,.343,.145)
        s.drops(.036,9,.241,.32,.36,277)
        s.save(-19.6,.17,.67)
    elif key=="bubble":
        s.drops(0,12,.554,.35,.47,384)
        s.drops(.14,6,.542,.13,.38,834)
        s.air(0,149,780,.137,.127,.074)
        s.save(-27.2,.149,.58)
    elif key=="hiss":
        s.air(.0,730,7900,.134,.24,.022,-.29,27)
        s.air(.021,1550,9700,.188,.156,.053,.29)
        s.air(0,198,1730,.224,.133,.012)
        s.chips(0,13,.31,.13,1290)
        s.save(-21.5,.18,.67)
    elif key=="seal":
        s.add(0,drum("low"),.93)
        s.air(0,45,720,.226,.63,.002)
        s.chips(.021,39,.631,.286)
        s.air(.104,417,6720,.24,.154,.139,-.29)
        for i,p in enumerate((50,57,62,69,74,76)):
            s.note(.148+i*.094,p,.35,390,.23*(-1)**i,"bell")
        s.echo(.117,.19)
        s.save(-17.4,.35,1.4)


def fight(name, key):
    s = Sound(name)
    u = s.g.uniform
    if key=="swing":
        s.air(0,325,2100,.061,.43,.071,-.47)
        s.air(.026,1400,6800,.045,.32,.069,.47)
        s.gliss(.023,484,125,.174,.20,.05,.17)
        s.clink(.081,1120,.129,.21,.058)
        s.save(-21,.096,.44)
    elif key=="shoot":
        s.tone(0,86,.067,.53,0,2.43,.001,.33)
        s.tone(0,u(239,285),.067,.53,0,5.16,.001,.47)
        s.air(.0,420,6100,.024,.37)
        s.gliss(0,1874,217,.171,.371)
        s.echo(.077,.27)
        s.save(-18.9,.17,.51)
    elif key=="hit":
        s.tone(0,u(86,127),.062,.69,0,1.91,.001,.31)
        s.click(.011,u(369,563),.43)
        s.air(0,176,1710,.026,.6)
        s.air(.009,1930,6100,.043,.22)
        s.chips(.018,7,.126,.152,359)
        s.save(-19.7,.154,.52)
    elif key=="hurt":
        s.tone(0,u(90,130),.085,.6,0,1.42,.001,.37)
        s.air(0,170,1340,.078,.41)
        t = timeline(.31)
        p = sweep(t,u(174,215),123,.066)
        throat = sin(p) + .23*sin(2*p) + .13*sin(3*p+.51)
        breath = noise(t,s.g,382,1870) + .32*noise(t,s.g,1100,3910)
        y = .67*throat + .62*breath * (.83 + .17*sin(p))
        s.add(.008,y*gate(t,.019,.057,.18),.54)
        s.tone(.023,657,.094,.15,0,.97,.014,.11)
        s.clink(.009,1101,.26,-.14,.063)
        s.save(-17.2,.128,.51)
    elif key=="alarm":
        for i in range(2):
            s.tone(i*.203,890,.071,.34,0,1.011,.005,.09)
            s.tone(i*.203,445,.086,.29,0,.99,.008,.04)
            s.add(i*.185,drum("kick"),.43)
        s.save(-19.6,.053,.31)
    elif key=="death":
        s.add(0,drum("low"),.73)
        s.air(0,169,1420,.221,.23)
        for i,p in enumerate((69,64,62,57,50)):
            s.note(i*.187,p,.41,239,.23*(-1)**i,"keys")
            s.note(i*.187,p+12,.19,196,0,"bell")
        s.gliss(.092,422,38,1.19,.24,-.18,.16)
        s.air(.19,600,6200,.272,.074,.062,.29,18)
        s.save(-17.1,.38,1.48)
    elif key=="roar":
        # Three glottal pulses with moving resonant cavities and gravelly breath.
        t = timeline(1.47)
        f = np.interp(t,[0,.07,.16,.4,.57,1.05,1.47],[39,69,113,91,99,63,42])
        f *= 1+.048*sin(TAU*t*21)+.026*sin(TAU*t*43.4)
        p = TAU * np.cumsum(f) / RATE
        pulse = sum(np.tanh(2.6 * sin(p*r+.6*sin(p*1.54))) for r in (1,.985,.503))
        breath = noise(t,s.g,118,3640)
        pulse += .49*breath
        shape = (.83+.17*sin(p/3.8)) * gate(t,.119,.62,.84)
        for lo,hi,amp in ((67,266,.46),(361,710,.69),(1210,1810,.47),(2120,3100,.28)):
            s.add(0,filt(pulse,lo,hi)*shape,amp)
        s.add(0,drum("low"),.81)
        s.air(.047,91,530,.272,.22,.16,-.36)
        s.air(.091,214,3290,.294,.119,.13,.36)
        s.chips(.23,21,.97,.16,231)
        s.save(-15.5,.265,1.37)
    elif key=="bomb":
        s.tone(0,49,.159,.72,0,3.56,.001,.57)
        s.air(.0,46,315,.226,.82)
        s.air(.009,216,2100,.11,.62)
        s.air(.002,1120,7900,.056,.39)
        s.air(.104,67,870,.141,.37,.013,-.43)
        s.air(.152,134,1130,.143,.22,.008,.43)
        s.chips(.019,44,.684,.44,277)
        s.save(-15.6,.27,1.23)
    elif key=="charge":
        s.gliss(0,128,973,.721,.37,.17,.26)
        s.gliss(.01,136,1017,.7,.27,-.17,.17)
        s.air(.032,230,3890,.066,.224,.557,.05,31)
        s.air(0,92,530,.082,.34,.471,-.16)
        s.save(-20.2,.136,.71)
    elif key=="riposte":
        # A delayed second tine over the low sword stop.
        s.tone(0,112,.057,.70,bend=2.6,bright=.19)
        s.clink(.002,1319,.54,-.22,.075)
        s.clink(.04,1976,.36,.30,.086)
        s.air(.01,700,6300,.046,.14)
        s.gliss(.01,175,720,.11,.25)
        s.save(-18.5,.13,.38)
    elif key=="trinity":
        for i, note in enumerate((659,988,1319)):
            s.tone(i*.057,note,.075+i*.013,.37,.24*(i-1),1.036,.003,.18)
        s.tone(.101,164,.082,.52,bend=1.49)
        s.air(.105,910,6050,.052,.12)
        s.echo(.094,.13)
        s.save(-19.8,.12,.42)
    elif key=="ion_snap":
        s.gliss(0,1360,256,.097,.34,-.1,.19)
        s.gliss(.018,1720,2360,.073,.17,.25)
        s.tone(.01,210,.047,.42,bend=1.68)
        s.air(0,1540,5600,.036,.16)
        s.echo(.042,.22)
        s.save(-22,.073,.32)
    elif key=="fuse_pop":
        s.tone(0,74,.104,.67,bend=2.26,bright=.22)
        s.air(.002,152,3160,.08,.60)
        s.chips(.009,14,.143,.20,612)
        s.gliss(.003,735,93,.132,.24,.16)
        s.save(-19.4,.14,.58)
    elif key=="lash_crack":
        s.air(0,1410,6500,.021,.60,.001,.15,63)
        s.tone(.003,131,.05,.54,bend=3.26,bright=.14)
        s.gliss(.012,2380,711,.085,.24,-.11,.42)
        s.chips(.013,6,.052,.12,1710)
        s.save(-21.7,.077,.29)
    elif key=="blast":
        s.air(0,116,3900,.183,.53,.005,.0,36)
        s.air(.06,1260,6500,.16,.19,.012,-.46)
        s.air(.053,1230,6300,.21,.18,.008,.46)
        s.tone(0,71,.206,.71,0,2.3,.001,.46)
        s.gliss(.011,951,87,.44,.31,.14,.37)
        s.gliss(.023,478,106,.57,.32,-.16,.53)
        s.echo(.089,.22)
        s.save(-16.7,.25,.94)


def kitchen(name):
    s = Sound(name)
    if name=="bell":
        s.click(0,363,.56)
        s.clink(.011,1318.51,.61,-.13,.22)
        s.clink(.156,987.77,.47,.17,.26)
        s.save(-20.2,.176,.79)
    elif name=="tea":
        s.clink(0,880,.52,-.23,.066)
        s.air(.079,420,4100,.151,.138,.204,-.13)
        s.air(.105,1130,7200,.132,.084,.131,.19)
        s.drops(.094,57,.411,.154,.30,862)
        s.gliss(.099,361,720,.492,.186,.09,.071)
        s.clink(.543,1318.51,.36,.19,.119)
        s.save(-20.6,.129,.73)
    elif name=="cook":
        s.click(0,246,.46)
        s.clink(.02,619,.43,-.13,.089)
        s.air(.031,680,2730,.113,.19,.053,-.34)
        s.air(.054,2180,9700,.171,.25,.041,.33)
        s.chips(.086,22,.35,.166,1306)
        s.click(.22,409,.43)
        s.clink(.315,839,.26,.24,.089)
        s.save(-22.5,.127,.58)
    elif name=="serve":
        s.air(.0,500,2470,.049,.22,.05)
        s.tone(.059,161,.051,.66,0,1.33)
        s.clink(.064,880,.56,-.08,.122)
        s.clink(.097,1174.66,.43,.12,.115)
        s.note(.156,88,.26,117,0,"shine")
        s.save(-20,.142,.53)
    elif name=="angry":
        s.add(0,drum("tom"),.49)
        for i,(f,end) in enumerate(((389,201),(327,129))):
            t = timeline(.228)
            p = sweep(t,f,end,.092)
            y = sin(p+.48*sin(p*2)) + .36*sin(p*2.04) + .13*noise(t,s.g,660,2600)
            y *= gate(t,.019,.105,.115)
            s.add(.019+i*.216,y,.44,-.19+.38*i)
        s.chips(.013,6,.15,.13)
        s.save(-19.2,.169,.62)


UI = "click back select deny buy upgrade launch open type win cash clue achievement whoosh servo thruster landing".split()
MINE = "step dig break pickup splash rope jump hiss bubble seal".split()
FIGHT = "swing shoot hit hurt death alarm roar bomb charge blast riposte trinity ion_snap fuse_pop lash_crack".split()
KITCHEN = "bell tea cook serve angry".split()
VARIANTS = {"step":3, "dig":3, "break":2, "hit":3, "hurt":2, "shoot":2}


def render(keys):
    for key in keys or UI + MINE + FIGHT + KITCHEN:
        for i in range(VARIANTS.get(key,1)):
            name = key + (str(i+1) if i else "")
            if key in UI:
                ui(name)
            elif key in MINE:
                mine(name,key)
            elif key in FIGHT:
                fight(name,key)
            elif key in KITCHEN:
                kitchen(name)
            else:
                raise KeyError(key)


if __name__=="__main__":
    render(sys.argv[1:])
