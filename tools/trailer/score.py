"""Musique et sons originaux du trailer, synthétisés et calés sur les événements du film.
usage : python3 score.py film_film.json sortie.wav"""
import json, sys, wave, numpy as np
SR = 44100; film = json.load(open(sys.argv[1])); rng = np.random.default_rng(13)
starts = {}; t = 0; ev = []
for s in film['shots']:
    starts[s['name']] = t
    ev += [(t + e[1], e[0], e[2]) for e in (s['snd'] or [])]; t += len(s['cam']) / film['fps']
TOTAL = t; N = int((TOTAL + 2) * SR); dry = np.zeros((2, N)); wet = np.zeros((2, N)); sfx = np.zeros((2, N))
def T(d): return np.arange(int(d * SR)) / SR
def put(bus, at, x, g=1, pan=0):
    i = int(at * SR)
    if i >= N or i < 0: return
    x = x[..., :N - i]; L, R = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
    x = np.atleast_2d(x); bus[0, i:i + x.shape[1]] += x[0] * g * L * 1.41; bus[1, i:i + x.shape[1]] += x[-1] * g * R * 1.41
def filt(x, lo=0, hi=20000, o=2):
    f = np.fft.rfftfreq(len(x), 1 / SR); X = np.fft.rfft(x); H = 1 / (1 + (f / hi) ** (2 * o))
    if lo: H = H * (f / lo) ** (2 * o) / (1 + (f / lo) ** (2 * o))
    return np.fft.irfft(X * H, len(x))
def noise(d): return rng.standard_normal(int(d * SR))
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
def env(d, a, r): x = T(d); return np.minimum(1, x / a) * np.minimum(1, np.maximum(0, (d - x) / r))
def saw(f, d, n=5, det=.006, bright=1800):
    x = T(d); o = np.zeros(len(x))
    for k in range(n):
        ff = f * (1 + det * (k - (n - 1) / 2) / n * 2); ph = rng.random() * 6.28 + .3 * np.sin(2 * np.pi * (4.6 + .3 * k) * x) * .12
        for h in range(1, int(min(28, bright * 2.6 / ff)) + 1): o += np.sin(2 * np.pi * ff * h * x + ph * h) / h / (1 + (ff * h / bright) ** 2)
    return o / n
def bell(f, d=9, g=1):
    x = T(d); o = 0
    for r, a, k in [(.5, .9, .22), (1, 1, .33), (1.19, .75, .5), (1.5, .45, .7), (2, .85, .6), (2.51, .3, 1.1), (2.66, .25, 1.3), (3.01, .35, 1.5), (4.17, .25, 2.4), (5.43, .16, 3.6), (6.8, .1, 5)]:
        o = o + a * np.exp(-x * k * 1.15) * (np.sin(2 * np.pi * f * r * x) + .6 * np.sin(2 * np.pi * f * r * 1.0035 * x + 1))
    return (o * np.minimum(1, x / .003) + filt(noise(d), 800, 5000) * np.exp(-x * 45) * .5) * g * .3
def drum(f=52, d=1.4, p=2.2, n=.25):
    x = T(d); ph = 2 * np.pi * np.cumsum(f * (1 + p * np.exp(-x * 38))) / SR
    return np.tanh(np.sin(ph) * 1.6) * np.exp(-x * 4.2) + filt(noise(d), 150, 2600) * np.exp(-x * 26) * n * 2
def choir(m, d):
    x = T(d); f = hz(m); o = np.zeros(len(x))
    for v in range(5):
        ff = f * (1 + (v - 2) * .0032); vib = .011 * f * np.cumsum(np.sin(2 * np.pi * (4.7 + v * .23) * x + v)) / SR * 2 * np.pi
        for h in range(1, 22):
            q = ff * h; a = sum(A * np.exp(-((q - F) / B) ** 2) for F, B, A in [(420, 130, 1), (780, 160, .7), (2500, 350, .16), (3300, 400, .08)]) + .15 / h
            if q < 6000: o += a * np.sin(2 * np.pi * q * x + vib * h + v * h * 1.7)
    return (o / 6 + filt(noise(d), 1500, 5000) * .02) * env(d, min(.9, d * .3), min(1.2, d * .35))
def braam(m, d=2.4):
    x = T(d); o = sum(saw(hz(m + k), d, 5, .012, 1100) for k in (0, -12, 7)); return np.tanh(o * 1.5) * np.minimum(1, x / .02) * np.exp(-x * 1.15) * (1 + .25 * np.sin(2 * np.pi * 7 * x) * np.exp(-x * 2))
S = starts; D = 50  # ré
# --- I. mer / cloche / éveil : nappe, choeur, glas lointain
for at, d, ns in [(0, 7, [26, 38, 45]), (6.5, 5.4, [26, 38, 46, 53]), (11.5, 6.4, [29, 41, 48, 57])]:
    for i, m in enumerate(ns): put(wet, at, saw(hz(m), d, 5, .008, 500 + at * 40) * env(d, 1.6, 1.8), .17, (-1) ** i * .4)
for at, d, m in [(2.4, 4.4, 62), (6.5, 2.6, 65), (8.9, 2.8, 64), (11.5, 3, 69), (14.3, 3.4, 67)]: put(wet, at, choir(m, d), .16, .2); put(wet, at, choir(m - 12, d), .14, -.3)
# --- II. chevauchée -> gardiens : 120 à la noire
A0, A1 = S['monture'], S['silence']; bars = [(38, [62, 65, 69]), (39, [63, 67, 70]), (43, [62, 67, 70]), (45, [61, 64, 69])]; pat = [0, 12, 7, 12, 3, 12, 7, 15]
k = 0; at = A0
while at < A1 - .01:
    root, ch = bars[k % 4]; p = (at - A0) / (A1 - A0); d = min(2, A1 - at); lvl = .55 + .45 * p; combat = at >= S['lame'] - .1
    put(wet, at, saw(hz(root - 12), d, 5, .01, 700) * env(d, .03, .12), .3 * lvl)
    for i, c in enumerate(ch): put(wet, at, saw(hz(c), d, 5, .009, 1100 + 1500 * p) * env(d, .12, .25), .085 * lvl * (1 if combat else .8), (i - 1) * .6)
    if combat:
        for c in ch[::2]: put(wet, at, choir(c + (12 if p > .72 else 0), d), .11 * lvl, .15)
    for q in range(16):
        tt = at + q * .125
        if tt >= A1 - .05: break
        m = root + pat[q % 8] + (12 if combat else 0); x = saw(hz(m), .16, 3, .005, 1500 + 2200 * p) * np.exp(-T(.16) * 17) * np.minimum(1, T(.16) / .004); put(dry, tt, x, (.22 if q % 4 else .34) * lvl, .5 * (-1) ** q); put(wet, tt, x, .1 * lvl)
    hits = [0, 3, 6, 8, 11, 14] if not combat else [0, 2, 3, 6, 8, 10, 11, 12, 14, 15]
    for q in hits:
        if at + q * .125 < A1 - .05: a = 1 if q in (0, 8) else .5; put(dry, at + q * .125, drum(50 if q in (0, 8) else 78, .9), .42 * a * lvl, 0 if a == 1 else (-1) ** q * .4); put(wet, at + q * .125, drum(60, .6), .12 * a * lvl)
    if combat:
        for q in range(0, 16, 2): put(dry, at + q * .125, filt(noise(.06), 6000, 14000) * np.exp(-T(.06) * 70), .07 * lvl, .3)
    at += 2; k += 1
mel = [(0, 74, 1.5), (1.5, 77, .5), (2, 79, 2), (4, 77, 1), (5, 74, 1), (6, 73, 2)]
for b in range(0, 6):
    for o, m, d in mel:
        tt = S['lame'] + b * 8 + o
        if tt + .2 < A1: d = min(d, A1 - tt); put(wet, tt, saw(hz(m), d, 5, .007, 2600) * env(d, .06, .15), .11); put(wet, tt, saw(hz(m - 12), d, 5, .007, 2000) * env(d, .06, .15), .1, -.3)
for n in ['encre', 'braise', 'givre', 'odrane', 'vieuxbois', 'sepia', 'ignace', 'halvard', 'r1', 'morne']: put(wet, S[n], braam(38 if n not in ('vieuxbois', 'ignace') else 39), .34); put(dry, S[n], drum(40, 1.8, 3, .5), .75)
# --- III. silence, choc, titre
z = S['silence']; put(wet, z, saw(hz(26), 5.6, 5, .01, 260) * env(5.6, 1, .6), .28); put(wet, z + .5, choir(74, 4.6), .07, .4); put(wet, z + .7, choir(75, 4.4), .05, -.4)
for q in range(5): put(dry, z + .5 + q, drum(44, .6, .6, .02), .34); put(dry, z + .72 + q, drum(40, .5, .5, .02), .22)
c = S['choc']
for q in range(18): put(dry, S['morne'] + 1 + q * .25, drum(56 + q, .5), .16 + .02 * q)
d = 2.9; x = T(d); put(wet, S['titre'] - d - .02, filt(noise(d), 300, 7000) * (x / d) ** 3, .3); put(wet, S['titre'] - d, saw(hz(38), d, 5, .02, 3000) * (x / d) ** 2, .22)
z = S['titre']
for m in [26, 38, 45, 50, 57, 62, 65, 69]: put(wet, z, saw(hz(m), 7, 5, .008, 1500) * np.minimum(1, T(7) / .02) * np.exp(-T(7) * .42), .15, (m % 5 - 2) * .25)
for m in (62, 69, 74): put(wet, z, choir(m, 6.6), .15, (m - 68) * .08)
put(dry, z, drum(34, 3, 3.4, .8), 1.1); put(wet, z + 4, bell(hz(50), 5), .28)
# --- bruitages calés sur l'image
def one(n, g):
    if n == 'toll': return bell(hz(38), 9), .75 * min(g, 1.4), 'w'
    if n == 'boom': return drum(38, 2, 3, .4), .3, 'd'
    if n in ('whoosh', 'whoosh2'):
        d = .3 if n == 'whoosh' else .48; x = T(d); return filt(noise(d), 350 if n == 'whoosh2' else 700, 3800) * np.sin(np.pi * x / d) ** 2, .3, 's'
    if n == 'hit': x = T(.35); return filt(noise(.35), 300, 5500) * np.exp(-x * 26) + np.tanh(3 * np.sin(2 * np.pi * 90 * x * np.exp(-x * 3))) * np.exp(-x * 15) + sum(np.sin(2 * np.pi * f * x) * np.exp(-x * 20) for f in (1830, 2710, 3970)) * .12, .42, 's'
    if n == 'parry': x = T(1.6); return sum(np.sin(2 * np.pi * f * x + f) * np.exp(-x * k) * a for f, k, a in ((1244, 3, .5), (2093, 4, .5), (3322, 5, .4), (4890, 7, .3), (6644, 10, .2))) + filt(noise(1.6), 2000, 9000) * np.exp(-x * 40), .42, 's'
    if n == 'slam': x = T(1.3); return drum(36, 1.3, 3, .9) + filt(noise(1.3), 60, 900) * np.exp(-x * 5), .62, 's'
    if n == 'roar':
        d = 1.5; x = T(d); f = 62 / g ** .35 * (1 + .35 * np.sin(np.pi * x / d)); ph = 2 * np.pi * np.cumsum(f * (1 + .05 * filt(noise(d), 0, 40) * 8)) / SR; o = sum(np.sin(ph * h) / h ** .6 for h in range(1, 24)); return np.tanh(filt(o, 90, 1100) * .9 + filt(noise(d), 200, 1500) * .5) * np.sin(np.pi * x / d) ** .7, .36, 's'
    if n == 'sea': d = 11; x = T(d); return filt(noise(d), 120, 900) * (.55 + .45 * np.sin(2 * np.pi * x / 4.6)) * env(d, 2, 4), .13, 's'
    if n == 'wind': d = 5; x = T(d); return filt(noise(d), 250, 850) * (.6 + .4 * np.sin(2 * np.pi * x / 2.7 + 1)) * env(d, 1, 1.5), .1 * g, 's'
    if n == 'fire': d = 3.4; o = filt(noise(d), 60, 500) * .5; i = rng.integers(0, len(o) - 900, 90); 
    if n == 'fire':
        for q in i: o[q:q + 400] += rng.standard_normal(400) * np.exp(-np.arange(400) / 60) * .9
        return o * env(d, .2, .5), .13, 's'
    if n == 'gallop':
        d = 5.4 if g == 1 else 1.9; o = np.zeros(int(d * SR) + 9000)
        for b in np.arange(0, d - .1, .44 if g == 1 else .36):
            for u, a in ((0, .7), (.09, .8), (.2, 1)): i = int((b + u) * SR); h = drum(70, .16, 1.5, .5); o[i:i + len(h)] += h[:len(o) - i] * a
        return o, .26 * g, 's'
    if n == 'steps':
        o = np.zeros(int(5.2 * SR) + 9000)
        for b in np.arange(.3, 5, .55): i = int(b * SR); h = filt(noise(.12), 200, 2200) * np.exp(-T(.12) * 40); o[i:i + len(h)] += h
        return o, .22, 's'
    if n == 'rise': x = T(1.2); return filt(noise(1.2), 900, 4000) * np.exp(-((x - .5) / .22) ** 2) * .5 + sum(np.sin(2 * np.pi * f * x) for f in (2200, 3100)) * np.exp(-x * 7) * .1, .3, 's'
    return None
for tt, n, g in ev:
    r = one(n, g)
    if r: x, v, b = r; put({'w': wet, 'd': dry, 's': sfx}[b], tt, x, v, rng.uniform(-.25, .25) if b == 's' else 0); b == 's' and put(wet, tt, x, v * .3)
# réverbération de nef : bruit décroissant, sombre
L = int(3.6 * SR); x = np.arange(L) / SR; F = 2 ** int(np.ceil(np.log2(N + L))); out = dry + sfx
for c in range(2):
    ir = filt(rng.standard_normal(L), 90, 3600, 1) * np.exp(-x * 1.9) * np.minimum(1, x / .012); ir /= np.sqrt((ir ** 2).sum())
    out[c] += wet[c] * .62 + np.fft.irfft(np.fft.rfft(wet[c], F) * np.fft.rfft(ir, F), F)[:N] * .5
# creux avant l'impact du titre, maître
i = int((S['titre'] - .16) * SR); out[:, i:int(S['titre'] * SR)] *= .12
M = int(TOTAL * SR); out = np.stack([filt(o, 24, 17000) for o in out])[:, :M]; blk = 2048; e = np.sqrt(np.convolve((out ** 2).mean(0), np.ones(blk * 4) / (blk * 4), 'same')); ref = np.percentile(e, 92)
out = out / ref * .24 / np.maximum(1, (e / ref)) ** .45; out = np.tanh(out * 1.15); out *= np.minimum(1, (M - np.arange(M)) / (1.6 * SR)); out *= .94 / np.abs(out).max()
w = wave.open(sys.argv[2], 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((out.T * 32767).astype('<i2').tobytes()); w.close(); print('son', round(TOTAL, 2), 's rms', round(float(np.sqrt((out ** 2).mean())), 3))
