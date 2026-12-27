"""Synthesise the placeholder sound effects. Run: python tools/make_sounds.py"""
import numpy as np, wave, os
R = 44100; D = os.path.join(os.path.dirname(__file__), '..', 'game', 'sounds'); rng = np.random.default_rng(7)
def save(n, x):
    x = x / np.abs(x).max() * .85; w = wave.open(os.path.join(D, n + '.wav'), 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes()); w.close()
T = lambda s: np.arange(int(R * s)) / R
def band(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / R); f *= 1 / (1 + (lo / np.maximum(q, 1)) ** 4) / (1 + (q / hi) ** 4); return np.fft.irfft(f, len(x))
t = T(.55); n = rng.standard_normal(len(t)); wob = np.sin(2 * np.pi * (260 * np.exp(-7 * t) + 70) * t)
save('splat', band(n, 200, 1800) * np.exp(-14 * t) * 3 + wob * np.exp(-9 * t) + band(n, 500, 3000) * np.exp(-((t - .2) / .06) ** 2) * .8)
t = T(.35); save('thud', np.sin(2 * np.pi * (45 + 90 * np.exp(-25 * t)) * t) * np.exp(-12 * t) + band(rng.standard_normal(len(t)), 80, 500) * np.exp(-30 * t))
def voice(s, f0):
    t = T(s); ph = 2 * np.pi * np.cumsum(f0(t)) / R; src = sum(np.sin(k * ph) / k for k in range(1, 24)) + .25 * rng.standard_normal(len(t))
    return t, band(src, 180, 650) + .5 * band(src, 700, 1300)
t, v = voice(.9, lambda t: 95 + 60 * np.sin(np.pi * t / .9) + 8 * np.sin(2 * np.pi * 27 * t)); save('roar', np.tanh(v * 2.5 * np.sin(np.pi * np.minimum(t / .9, 1)) ** .6))
t, v = voice(.7, lambda t: 210 + 170 * np.abs(np.sin(2 * np.pi * 4.3 * t))); save('hoot', v * np.abs(np.sin(2 * np.pi * 4.3 * t)) ** .7 * np.exp(-1.2 * t))
t = T(.22); save('servo', np.sign(np.sin(2 * np.pi * (180 + 900 * t) * t)) * .3 * np.sin(np.pi * t / .22) + np.sin(2 * np.pi * 620 * t) * np.exp(-40 * t))
t = T(8); hum = sum(np.sin(2 * np.pi * f * t + p) * a for f, a, p in ((50, 1, 0), (100, .5, 1), (150, .22, 2), (37.5, .6, .5))) * (1 + .25 * np.sin(2 * np.pi * t / 8))
air = np.fft.irfft(np.fft.rfft(rng.standard_normal(len(t))) * (np.fft.rfftfreq(len(t), 1 / R) < 400), len(t)); save('lab_hum', hum * .35 + air * 1.2)
