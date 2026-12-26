"""Original music and sound effects, synthesised from scratch (nothing sampled, nothing to license).

usage: build_music.py [ids...]   Writes public/music/<id>.wav and public/sfx/*.wav
Each track has an A part (hook) and a B part that starts exactly on `reveal`, then resolves on `logo`.
"""
import json, sys, zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve

ROOT = Path(__file__).resolve().parent.parent
SR = 44100
tau = 2 * np.pi
def T(d): return np.arange(int(d * SR)) / SR
def filt(x, kind, f, order=2): return sosfilt(butter(order, f, kind, fs=SR, output="sos"), x)
def hz(m): return 440 * 2 ** ((m - 69) / 12)
def fade(x, a=.002, r=.01):
    n, m = int(a * SR), int(r * SR); x = x.copy()
    if n: x[:n] *= np.linspace(0, 1, n)
    if m: x[-m:] *= np.linspace(1, 0, m)
    return x

# ---------- instruments ----------
def kalimba(m, d=1.4):
    t, f = T(d), hz(m)
    return fade(np.sin(tau*f*t)*np.exp(-t*3.6) + .28*np.sin(tau*f*2.0*t)*np.exp(-t*6) + .2*np.sin(tau*f*5.42*t)*np.exp(-t*26) + .08*np.sin(tau*f*8.9*t)*np.exp(-t*45), .001, .05)
def epiano(m, d=2.):
    t, f = T(d), hz(m)
    body = np.sin(tau*f*t + 1.3*np.exp(-t*3)*np.sin(tau*f*t)); tine = .16*np.sin(tau*f*t + 1.2*np.exp(-t*12)*np.sin(tau*f*14*t))
    return fade((body + tine*np.exp(-t*7)) * np.exp(-t*1.5), .004, .12)
def felt(m, d=2.6):
    t, f = T(d), hz(m); x = sum(np.sin(tau*f*k*np.sqrt(1+.0004*k*k)*t) * np.exp(-t*(1.1+.75*k)) / k**1.7 for k in range(1, 9))
    return fade(x, .006, .2)
def pizz(m, d=.5):
    t, f = T(d), hz(m); x = sum(np.sin(tau*f*k*t) * np.exp(-t*(9+5*k)) / k**1.1 for k in range(1, 10))
    return fade(x, .001, .05)
def box(m, d=1.8):
    t, f = T(d), hz(m); return fade((np.sin(tau*f*t) + .35*np.sin(tau*f*3.01*t)*np.exp(-t*5) + .15*np.sin(tau*f*6.3*t)*np.exp(-t*14))*np.exp(-t*2.8), .001, .1)
def pad(m, d, cut=6):
    t, f = T(d), hz(m); x = 0
    for det in (-.05, .0, .055):
        ff = f * 2 ** (det/12); x = x + sum(np.sin(tau*ff*k*t + k*det*40) / k**1.8 for k in range(1, cut))
    env = np.minimum(1, t/.35) * np.minimum(1, (d-t)/.45); return x * np.clip(env, 0, 1) / 3
def bass(m, d):
    t, f = T(d), hz(m); x = np.tanh(1.7*(np.sin(tau*f*t) + .25*np.sin(tau*2*f*t)*np.exp(-t*6))); return fade(x*np.exp(-t*1.1), .006, .05)
def kick(v=1.):
    t = T(.34); ph = tau*np.cumsum(46 + 105*np.exp(-t*38))/SR; return fade(np.tanh(1.5*np.sin(ph))*np.exp(-t*10.5) + .22*np.exp(-t*400)*np.sin(tau*2400*t), .0005, .05)*v
def noise(d, seed): return np.random.default_rng(seed).standard_normal(int(d*SR))
def snap(seed=1):
    x = np.zeros(int(.24*SR)); n = filt(noise(.24, seed), "bandpass", [1150, 5200]); t = T(.24)
    for o, a in ((0, .55), (.011, .5), (.023, 1.)):
        i = int(o*SR); x[i:] += a*(n*np.exp(-t*(120 if o < .02 else 24)))[:len(x)-i]
    return fade(x*.55, .0005, .03)
def rim(): t = T(.09); return fade((np.sin(tau*1720*t) + .6*np.sin(tau*820*t))*np.exp(-t*62), .0005, .02)*.5
def hat(d=.05, seed=2): t = T(d); return fade(filt(noise(d, seed), "highpass", 7800)*np.exp(-t*(3.4/d)), .0005, .01)*.5
def shaker(seed=3): t = T(.1); return fade(filt(noise(.1, seed), "bandpass", [5200, 11000])*np.sin(np.pi*t/.1)**2, .001, .01)*.42
def sleigh(seed=5):
    t = T(.22); x = sum(np.sin(tau*f*t + f) for f in (4210, 5130, 6380, 7420, 8810, 9900))/6
    return fade((x*.8 + .5*filt(noise(.22, seed), "highpass", 6500))*np.exp(-t*17), .001, .03)*.4

IR = None
def reverb(x, wet_len=2.0):
    global IR
    if IR is None:
        t = T(wet_len); IR = [filt(np.random.default_rng(s).standard_normal(len(t))*np.exp(-t*3.6), "bandpass", [260, 6200])*.018 for s in (11, 12)]
    return np.stack([fftconvolve(x, ir)[:len(x)] for ir in IR])

# ---------- tracks ----------
PROG = {  # semitone offsets from the key: warm, open voicings
    "groove": [(0, [4, 7, 11, 14]), (-3, [0, 4, 7, 11]), (5, [9, 12, 16, 19]), (7, [7, 11, 14, 17])],
    "tender": [(0, [4, 7, 14]), (5, [9, 12, 16]), (-3, [4, 7, 12]), (5, [9, 14, 17])],
}
def track(vid, s, tm):
    beat, rev, logo, end = tm["beat"], tm["reveal"], tm["logo"], tm["end"]
    N = int((end + 1.2)*SR); root = 48 + s["key"] - (12 if s["key"] > 7 else 0); rng = np.random.default_rng(zlib.crc32(vid.encode()))
    dry, send, low = np.zeros(N), np.zeros(N), np.zeros(N); duck = np.ones(N)
    def put(bus, x, at, g):
        i = int(round(at*SR))
        if i < 0: x, i = x[-i:], 0
        if i < N: k = min(len(x), N-i); bus[i:i+k] += x[:k]*g
    def play(x, at, g, wet=.35): put(dry, x, at, g); put(send, x, at, g*wet)
    def hit(at, v=1.):
        put(dry, kick(), at, .62*v); i = int(at*SR); n = int(.2*SR)
        if 0 <= i < N: k = min(n, N-i); duck[i:i+k] = np.minimum(duck[i:i+k], (1-.55*v*np.exp(-np.arange(n)/SR*17))[:k])
    pent = [0, 2, 4, 7, 9, 12, 14, 16]
    A, nA = s["a"], int(round(rev/beat))
    tA = [k*beat for k in range(nA)]
    minor = [0, 3, 7, 10]
    if A in ("sparse", "pizz"):
        voice = kalimba if A == "sparse" else pizz
        seq = [0, 7, 4, 9, 7, 12, 4, 2] if A == "sparse" else [0, 4, 7, 4, 9, 7, 4, 2]
        for k, t in enumerate(tA):
            play(voice(root+12+seq[k % 8]), t, .34); play(voice(root+12+pent[rng.integers(3, 8)]), t+beat*.5, .17)
            if A == "pizz" and k % 2 == 0: play(pizz(root-12+(0 if k % 4 == 0 else 7), .4), t, .36, .15)
            if k % 2: play(rim(), t, .3)
        put(low, pad(root, rev+.3), 0, .1); put(low, pad(root+7, rev+.3), 0, .08)
    elif A == "blocks":
        riff = [0, 7, 3, 10, 12, 10, 7, 3]
        for k in range(nA*2):
            t = k*beat/2; play(pizz(root+12+riff[(k*3) % 8], .3), t, .26, .2)
            if k % 2 == 0: play(bass(root-12+(0 if (k//8) % 2 == 0 else -4), beat*.8), t, .34, 0); hit(t, .75)
            else: play(hat(), t, .2, .1)
            if k % 4 == 2: play(snap(k), t, .3)
    elif A == "tension":
        for c in (0, 3, 7): put(low, pad(root-12+c, rev+.2, 9), 0, .15)
        for k, t in enumerate(tA): put(dry, kick(), t, .4); put(dry, kick(), t+beat*.28, .22); play(hat(.03, k), t+beat/2, .12)
        d = noise(rev, 9)*np.linspace(0, 1, int(rev*SR))**3; play(filt(d, "bandpass", [600, 3800]), 0, .08)
    elif A == "lazy":
        for k in range(nA):
            t = k*beat; sag = -k*.55     # the band goes flat as the day goes on
            if k % 2 == 0:
                for c in (4, 7, 11, 14): play(epiano(root+c+sag*.35, 2.), t+.012*c/4, .13*(1-k/(nA*1.8)))
                hit(t, .8)
            else: play(snap(k), t, .32)
            play(bass(root-12+sag*.35, beat*.9), t, .36, 0); play(hat(.05, k), t+beat*.56, .2)
    elif A == "musicbox":
        for k, t in enumerate(tA):
            mel = [12, 7, 10, 7, 15, 12, 10, 7]; play(box(root+12+mel[k % 8]), t, .26, .8); play(box(root+minor[(k*2) % 4]), t+beat/2, .13, .8)
        put(low, pad(root-12, rev+.3), 0, .16); put(low, pad(root-5, rev+.3), 0, .1)
    elif A == "sleigh":
        for k in range(nA*2): play(sleigh(k), k*beat/2, .3 if k % 2 == 0 else .16, .5)
        for k, t in enumerate(tA): play(box(root+12+[12, 11, 7, 4, 9, 7, 4, 2][k % 8]), t, .28, .9)
        put(low, pad(root, rev+.3), 0, .13); put(low, pad(root+4, rev+.3), 0, .08); put(low, pad(root+7, rev+.3), 0, .08)
    elif A == "heartbeat":
        for k, t in enumerate(tA): v = .5 + .5*k/nA; put(dry, filt(kick(), "lowpass", 160), t, 1.05*v); put(dry, filt(kick(), "lowpass", 140), t+beat*.33, .72*v)
        for c in (0, 1): put(low, pad(root-12+c, rev+.1, 8)*np.linspace(.3, 1, int((rev+.1)*SR)), 0, .16)
    elif A == "rush":
        for k in range(nA*4):
            t = k*beat/4; play(hat(.04, k), t, .26 if k % 4 == 0 else .13, .1)
            if k % 2 == 0: play(pizz(root+12+[0, 3, 7, 3][(k//2) % 4]+(k//16), .22), t, .24, .15)
            if k % 4 == 0: hit(t, .85); play(bass(root-12, beat*.5), t, .34, 0)
    elif A == "muzak":
        for k in range(nA*2):
            t = (k + (.18 if k % 2 else 0))*beat/2; ch = [(0, [4, 7, 11]), (9, [0, 4, 7])][(k//8) % 2]
            if k % 8 in (0, 3, 6): [play(epiano(root+ch[0]%12+c, .8), t, .12) for c in ch[1]]
            if k % 4 in (0, 3): play(bass(root-12+(ch[0]+(7 if k % 8 > 3 else 0)) % 12, beat*.5), t, .3, 0)
            play(shaker(k), t, .3 if k % 2 == 0 else .18, .1); play(kalimba(root+12+[7, 9, 12, 9, 7, 4, 2, 4][k % 8], .7), t, .13)
    elif A == "tender":
        for k, t in enumerate(tA): play(felt(root+[0, 7, 14, 16][k % 4]), t, .3, .8); play(felt(root+12+[4, 2, 7, 9][k % 4]), t+beat*.5, .14, .8)
        put(low, pad(root-12, rev+.3), 0, .13)
        for k in range(nA*2): play(shaker(k), k*beat/2, .1, .1)     # rails
    elif A == "drone":
        put(low, pad(root-12, rev+.3), 0, .17); put(low, pad(root-5, rev+.3), 0, .08); play(felt(root+12, 3.), .02, .3, .9); play(felt(root+15, 3.), rev*.5, .2, .9)
    elif A == "triumph":
        cut = 4*beat
        for k in range(8):
            t = k*beat/2
            if t < cut: play(kalimba(root+12+[0, 4, 7, 12, 7, 12, 16, 19][k]), t, .32); [play(epiano(root+c, beat*.6), t, .09) for c in (4, 7, 12)] if k % 2 == 0 else None
        for k in range(4): hit(k*beat, .8); play(snap(k), (k+.5)*beat, .22)
        for k in range(nA-4): t = cut+k*beat; put(dry, filt(kick(), "lowpass", 170), t, .95); put(dry, filt(kick(), "lowpass", 150), t+beat*.3, .6)
        put(low, pad(root-12, rev-cut, 9), cut, .2); put(low, pad(root-11, rev-cut, 9), cut, .09)
    # a breath into the reveal, then the lift
    up = noise(.7, 21)*np.linspace(0, 1, int(.7*SR))**2.6; play(filt(up, "bandpass", [900, 7000]), rev-.7, .1, .6)
    B = s["b"]; prog = PROG[B]; nB = int(round((logo-rev)/beat))
    play(filt(noise(1.1, 22)*np.exp(-T(1.1)*5), "highpass", 5600), rev, .06, .6)
    # long films need chapters: lift, melody, a breath without drums, then everything; the last bars open up for the logo
    for k in range(nB):
        t = rev + k*beat; left = nB-k; ch = (k//16) % 4; last = left <= 4
        full, melody, high, breath = ch in (0, 1, 3) and not last, ch in (1, 3) or nB < 20, ch == 3, ch == 2 and left > 6
        r, notes = prog[((k//2) + (2 if breath else 0)) % 4]; r0 = root + r
        if k % 2 == 0:
            for j, c in enumerate(notes): play((epiano if B == "groove" else felt)(root+c, 2.*beat+.5), t+.012*j, .13 if B == "groove" else .2, .5)
            for c in notes[:2]: put(low, pad(root+c, 2*beat+.3), t, .14 if breath else .09)
        if k and k % 16 == 0: play(filt(noise(1.1, 22+k)*np.exp(-T(1.1)*5), "highpass", 5600), t, .045, .6)
        if B == "groove":
            if breath:
                for h in range(4): play(pizz(root+12+(notes*2)[h + (k % 2)*2], .4), t+beat*h/4, .17, .45)
                play(bass(r0-12, beat*.9), t, .3, 0); play(shaker(k), t+beat*.5, .14)
                if k % 2: play(rim(), t, .2)
                if k % 16 == 15: [play(snap(k+q), t+beat*q/4, .12+.07*q) for q in range(4)]
            else:
                hit(t, 1. if full else .7); play(bass(r0-12, beat*.45), t, .42, 0); play(bass(r0-12+(12 if k % 4 == 3 else 0), beat*.3), t+beat*.62, .3, 0)
                if k % 2 and not last: play(snap(k), t, .42)
                play(hat(.05, k), t+beat*.5, .3 if full else .18); play(shaker(k), t+beat*.25, .16); play(shaker(k+9), t+beat*.75, .16)
                if high: play(hat(.09, k+3), t+beat*.75, .12)
                for h, o in ((0, 0), (1, .5), (2, .75)):
                    if rng.random() < (.85 if melody else .4): play(kalimba(root+12+(12 if high and h else 0)+pent[(k*3+h*2+int(rng.integers(0, 2))) % 8]), t+beat*o, .17 if high else .2, .5)
        else:
            play(bass(r0-12, beat*.9), t, .26, 0); play(felt(root+12+pent[(k*3) % 8]), t+beat*.5, .15, .8)
            if melody and k % 2: play(kalimba(root+12+pent[(k*5+1) % 8]), t+beat*.25, .13, .8)
            if high: play(kalimba(root+24+pent[(k*3+2) % 5]), t+beat*.75, .08, .9)
            if not breath: hit(t, .5 if ch else .4) if k % 2 == 0 else play(rim(), t, .16)
            if high or ch == 1: play(shaker(k), t+beat*.5, .12); play(shaker(k+5), t, .08)
            if A == "sleigh": play(sleigh(k), t, .14, .5); play(sleigh(k), t+beat/2, .08, .5)
    # resolve on the logo: four stones, four notes
    for j, c in enumerate((0, 7, 12, 16)): play(kalimba(root+12+c, 2.2), logo+j*.13, .4, .8)
    for c in (0, 4, 7, 14): play(epiano(root+c, 2.8), logo+.39, .13, .7)
    put(low, pad(root-12, 2.6), logo+.3, .16); hit(logo+.39, .7)
    wet = reverb(send); mono = dry + low*duck
    st = np.stack([mono + wet[0]*1.0, mono + wet[1]*1.0]); n = int(end*SR); st = st[:, :n]
    f = int(.5*SR); st[:, -f:] *= np.linspace(1, 0, f)**1.4
    st = np.tanh(st*1.15); st = st/np.abs(st).max()*.84
    sf.write(ROOT/f"public/music/{vid}.wav", st.T, SR, subtype="PCM_16"); return vid

# ---------- sound effects ----------
def sfx():
    o = {}
    t = T(.05); o["tick"] = np.sin(tau*1900*t)*np.exp(-t*130)*.6
    t = T(.14); o["tap"] = np.sin(tau*(300+500*np.exp(-t*60))*t)*np.exp(-t*42) + .3*filt(noise(.14, 31), "highpass", 3000)*np.exp(-t*160)
    t = T(.16); o["pop"] = np.sin(tau*np.cumsum(420+620*(t/.16)**.5)/SR)*np.exp(-t*24)*np.minimum(1, t/.004)
    for name, d, a, b in (("whoosh", .42, 500, 5200), ("whooshbig", .75, 240, 3600)):
        t = T(d); n = noise(d, 41); lo, mid, hi = filt(n, "bandpass", [a, a*2.2]), filt(n, "bandpass", [a*2.2, a*5]), filt(n, "bandpass", [a*5, b*1.6]); p = t/d
        o[name] = (lo*np.exp(-((p-.3)/.2)**2) + mid*np.exp(-((p-.45)/.18)**2)*.8 + hi*np.exp(-((p-.58)/.16)**2)*.6)*np.sin(np.pi*p)
    t = T(.38); o["thud"] = np.tanh(2*np.sin(tau*np.cumsum(52+90*np.exp(-t*30))/SR)*np.exp(-t*13)) + .2*filt(noise(.38, 51), "lowpass", 900)*np.exp(-t*40)
    t = T(.9); o["ding"] = sum(a*np.where(t >= s0, np.sin(tau*f*(t-s0))*np.exp(-np.maximum(0, t-s0)*7), 0) for f, a, s0 in ((1046.5, .6, 0), (2093, .15, 0), (1568, .6, .11), (3136, .12, .11)))
    t = T(1.3); o["chime"] = sum(np.where(t >= i*.07, np.sin(tau*f*(t-i*.07))*np.exp(-np.maximum(0, t-i*.07)*4.4), 0) for i, f in enumerate((783.99, 987.77, 1174.66, 1567.98)))*.35
    t = T(.13); o["beep"] = fade(np.sign(np.sin(tau*2350*t))*.25 + np.sin(tau*2350*t)*.5, .003, .02)
    t = T(.5); g = ((t % .25) < .17).astype(float); o["buzz"] = filt(np.sign(np.sin(tau*158*t))*g, "lowpass", 900)*.55
    t = T(.06); o["key"] = filt(noise(.06, 61), "bandpass", [1500, 6000])*np.exp(-t*110) + .5*np.sin(tau*240*t)*np.exp(-t*90)
    t = T(.34); p = t/.34; o["paper"] = filt(noise(.34, 71), "bandpass", [1800, 9000])*(np.sin(np.pi*p)**.7)*(1+.8*np.sign(np.sin(tau*31*t+4*np.sin(tau*7*t))))*.4
    t = T(.36); o["boing"] = np.sin(tau*np.cumsum(260+150*np.sin(tau*(9+10*t)*t)*np.exp(-t*7)+300*t)/SR)*np.exp(-t*8)
    t = T(.5); o["heart"] = np.where(t < .2, np.sin(tau*56*t)*np.exp(-t*16), np.sin(tau*50*(t-.2))*np.exp(-np.maximum(0, t-.2)*18)*.75)
    t = T(.12); o["switch"] = np.sin(tau*980*t)*np.exp(-t*90)*.5 + .5*filt(noise(.12, 81), "bandpass", [2000, 7000])*np.exp(-t*150)
    t = T(.5); o["nope"] = np.sin(tau*196*t)*np.exp(-t*16) + np.where(t >= .13, np.sin(tau*155.6*(t-.13))*np.exp(-np.maximum(0, t-.13)*11), 0)
    t = T(1.1); o["riser"] = filt(noise(1.1, 91), "bandpass", [700, 6000])*(t/1.1)**2.6 + .25*np.sin(tau*np.cumsum(180+520*(t/1.1)**2)/SR)*(t/1.1)**2
    t = T(.9); o["shimmer"] = sum(np.sin(tau*f*t+f)*np.exp(-t*(4+i)) for i, f in enumerate((2093, 2637, 3136, 4186, 5274)))*.16*np.minimum(1, t/.05)
    t = T(.55); o["slam"] = np.tanh(3*np.sin(tau*np.cumsum(40+150*np.exp(-t*26))/SR)*np.exp(-t*8)) + .45*filt(noise(.55, 95), "lowpass", 2600)*np.exp(-t*18)
    for k, x in o.items():
        x = fade(x, .001, .012); sf.write(ROOT/f"public/sfx/{k}.wav", x/np.abs(x).max()*.8, SR, subtype="PCM_16")

if __name__ == "__main__":
    for d in ("music", "sfx"): (ROOT/"public"/d).mkdir(parents=True, exist_ok=True)
    S, TM = json.loads((ROOT/"scripts.json").read_text()), json.loads((ROOT/"src/timing.json").read_text())
    ids = sys.argv[1:] or list(TM)
    sfx()
    with ProcessPoolExecutor(4) as ex: print(*[f.result() for f in [ex.submit(track, i, S[i], TM[i]) for i in ids]])
