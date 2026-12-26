"""Makes every sound in the game from scratch, so there is nothing to license. Run: python tools/make_sounds.py"""
import wave, pathlib
import numpy as np

SR = 22050
OUT = pathlib.Path(__file__).parent.parent / "assets" / "sfx"
rng = np.random.default_rng(7)


def t(sec): return np.arange(int(SR * sec)) / SR


def band(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR)
    f[(q < lo) | (q > hi)] = 0
    return np.fft.irfft(f, len(x))


def noise(sec, lo, hi):
    n = band(rng.standard_normal(int(SR * sec)), lo, hi)
    return n / np.abs(n).max()


def decay(sec, k): return np.exp(-k * t(sec))


def save(name, x, peak=0.8):
    x = x / max(np.abs(x).max(), 1e-9) * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def tone(freqs, sec, k):
    return sum(a * np.sin(2 * np.pi * f * t(sec)) for f, a in freqs) * decay(sec, k)


def bubbles(sec, n, lo, hi):
    """Noise generated in the frequency domain wraps cleanly, and bubbles wrap by index, so it loops."""
    out = np.zeros(int(SR * sec))
    for _ in range(n):
        d = rng.uniform(.02, .06); tt = t(d); f = rng.uniform(lo, hi)
        b = np.sin(2 * np.pi * (f + f * 4 * tt) * tt) * np.sin(np.pi * tt / d) * rng.uniform(.2, 1)
        out[(rng.integers(len(out)) + np.arange(len(b))) % len(out)] += b
    return out


save("boil", bubbles(3, 240, 180, 520) + .5 * noise(3, 100, 500), .6)
save("foam", noise(2, 2500, 7000) + .4 * bubbles(2, 160, 700, 1600), .5)
save("steam", noise(3, 1800, 6000), .35)
save("pour", .8 * noise(1.5, 700, 3000) + bubbles(1.5, 110, 500, 1300), .5)
save("street", .6 * noise(6, 60, 300) + .12 * noise(6, 800, 2500), .25)
sz = noise(1.3, 1200, 9000) * decay(1.3, 3.2)
save("sizzle", sz)
save("clink", tone([(2100, 1), (3350, .5), (5200, .25)], .35, 16), .5)
save("put", tone([(240, 1), (410, .4)], .16, 34) + .25 * noise(.16, 300, 2000) * decay(.16, 50), .6)
coin = np.zeros(int(SR * .6))
for i, f in enumerate((1750, 2350, 2900)):
    c = tone([(f, 1), (f * 1.51, .5)], .4, 13); s = int(SR * .07 * i); coin[s:s + len(c)] += c
save("coin", coin, .5)
save("fold", noise(.09, 500, 2500) * decay(.09, 45), .5)
save("done", np.concatenate([tone([(660, 1), (1320, .3)], .11, 9), tone([(990, 1), (1980, .3)], .3, 9)]), .45)
save("no", tone([(170, 1), (174, .8)], .2, 12), .5)
save("spoon", noise(.14, 1500, 6000) * decay(.14, 28), .4)
save("splash", noise(.6, 400, 3500) * decay(.6, 6), .5)
save("bell", tone([(880, 1), (1762, .6), (2640, .35), (3710, .2)], 1.8, 2.6), .5)
save("knob", tone([(900, .6)], .05, 70) + .5 * noise(.05, 1000, 5000) * decay(.05, 80), .4)
save("sigh", noise(.5, 300, 1400) * np.sin(np.pi * t(.5) / .5) ** 2, .35)
save("step", noise(.07, 80, 700) * decay(.07, 55), .35)
fry = noise(2.4, 1500, 8000); pops = np.zeros(len(fry))
for _ in range(90):
    b = noise(.012, 2000, 9000) * decay(.012, 300) * rng.uniform(.4, 1); pops[(rng.integers(len(pops)) + np.arange(len(b))) % len(pops)] += b
save("fry", .45 * fry + pops, .45)
save("chop", noise(.05, 200, 3500) * decay(.05, 90) + .8 * tone([(190, 1), (330, .5)], .05, 60), .6)
save("toss", noise(.16, 900, 7000) * np.sin(np.pi * t(.16) / .16) ** 2, .4)
save("clang", tone([(320, 1), (507, .7), (1130, .4)], .5, 9), .5)
crowd = sum(band(rng.standard_normal(int(SR * 1.8)), f, f * 1.25) * (1 + .4 * np.sin(2 * np.pi * (3 + k) * t(1.8))) for k, f in enumerate([380, 520, 700, 950, 1300]))
save("cheer", crowd * np.minimum(t(1.8) / .15, 1) * np.exp(-1.6 * np.maximum(t(1.8) - .7, 0)), .5)
save("pool", tone([(1750, 1), (2900, .6), (4300, .3)], .09, 60) + .3 * noise(.09, 1500, 6000) * decay(.09, 120), .5)
save("shake", noise(.12, 1800, 7000) * np.sin(np.pi * t(.12) / .12) ** 2 + .5 * tone([(2600, 1), (3900, .5)], .12, 40), .4)
print(sorted(p.name for p in OUT.glob("*.wav")))
