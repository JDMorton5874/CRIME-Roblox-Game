"""Makes seamless engine loops from scratch: soft exhaust pulses, sent through an exhaust pipe and a muffler.
Every loop holds a whole number of engine cycles, and all filtering is circular, so the end meets the start exactly.
Exhaust impulse responses: engine-sim by Ange Yaghi, MIT licence."""
import numpy as np, scipy.io.wavfile as W, scipy.signal as S, subprocess, os, sys
SR = 44100
def ir(path, tail=0.2):
    sr, x = W.read(path); x = x.astype(float) / 32768
    x = x[:int(tail * sr)] * np.hanning(2 * int(tail * sr))[int(tail * sr):][:len(x[:int(tail * sr)])]
    return x / np.sqrt((x ** 2).sum())
IR = {k: ir(f"es/es/sound-library/new/{k}.wav", t) for k, t in (("mild_exhaust", .2), ("minimal_muffling_02", .18), ("mild_exhaust_reverb", .25))}
def shape(n, pts):
    """a smooth curve over frequency, in dB, as a zero-phase filter"""
    f = np.fft.rfftfreq(n, 1 / SR)
    fx, db = zip(*pts)
    return 10 ** (np.interp(np.log2(np.maximum(f, 10)), np.log2(fx), db) / 20)
def loop(rpm, order, banks, bankmix, tone, seed, width=1.0, secs=3.2, pipe="mild_exhaust", noise=.05):
    rng = np.random.default_rng(seed)
    cycles = round(secs * rpm / 120); n = int(round(cycles * 120 / rpm * SR)); N = len(order)
    cyc = n / cycles
    out = [np.zeros(n), np.zeros(n)]
    amp = 1 + rng.normal(0, .035, N); lag = rng.normal(0, .0012, N)   # no two cylinders are quite the same
    t = np.arange(int(cyc * .9)) / cyc                                 # one pulse, measured in engine cycles
    rise, fall = .028 * width, .075 * width
    p = np.where(t < rise, .5 - .5 * np.cos(np.pi * t / rise), np.exp(-(t - rise) / fall))
    p = p - np.interp(t, [0, rise * 2.2, .22, .5, .9], [0, 0, .16, .05, 0]) # the pipe pulls back a little after each push
    slow = np.interp(np.arange(cycles), np.linspace(0, cycles, 9), np.append(w := rng.normal(0, .02, 8), w[0]))
    for c in range(cycles):
        for k in range(N):
            at = (c + k / N + lag[k] + rng.normal(0, .0006)) * cyc
            a = amp[k] * (1 + slow[c] + rng.normal(0, .02))
            i = int(np.floor(at)); fr = at - i
            idx = (np.arange(len(p) + 1) + i) % n
            q = np.append(p, 0) * (1 - fr) + np.insert(p, 0, 0) * fr
            out[banks[k]][idx] += q * a
    def through(x, h):
        H = np.fft.rfft(np.pad(h, (0, max(0, n - len(h))))[:n]); return np.fft.irfft(np.fft.rfft(x - x.mean()) * H, n)
    a, b = through(out[0], IR[pipe]), through(out[1], IR[pipe])
    b = np.roll(b, int(.0011 * SR))                                    # the second pipe is a little longer
    x = a * (1 + bankmix) + b * (1 - bankmix)
    x /= np.sqrt((x ** 2).mean())
    # air rushing in: soft noise that breathes with the pulses, but never cuts out
    env = np.abs(S.hilbert(x)); env = .75 + .25 * env / env.mean()
    nz = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, n)) * shape(n, [(20, -60), (250, -14), (700, 0), (1800, -3), (4000, -14), (9000, -34), (20000, -60)]), n)
    x = x + nz / nz.std() * env * noise
    x = np.fft.irfft(np.fft.rfft(x) * shape(n, tone), n)
    # the pipe has one loud note of its own. Even that out, so all three rev ranges sound like the same car
    cs = np.array([45, 90, 180, 360, 720, 1440, 2900, 5800]); goal = np.array([-9, -5, -4, -7.5, -13, -20, -29, -42.])
    f = np.fft.rfftfreq(n, 1 / SR); fire = rpm / 120 * N
    use = cs > fire * .7
    for _ in range(30):
        P = np.abs(np.fft.rfft(x)) ** 2
        db = np.array([10 * np.log10(P[(f >= c / 1.414) & (f < c * 1.414)].sum() / P.sum() + 1e-9) for c in cs])
        g = np.where(use, np.clip(goal - db, -30, 30), 0) * .5
        g[~use] = g[use][0] * .5
        x = np.fft.irfft(np.fft.rfft(x) * shape(n, [(20, g[0] - 6)] + list(zip(cs, g)) + [(20000, g[-1] - 6)]), n)
    x /= np.sqrt((x ** 2).mean())
    x = np.tanh(x * .55) / .55                                         # rounds off the tallest peaks
    return x / np.sqrt((x ** 2).mean()) * .16
def judge(x):
    crest = np.abs(x).max() / np.sqrt((x ** 2).mean())
    k = int(.006 * SR); e = np.sqrt(np.fft.irfft(np.fft.rfft(x ** 2) * np.fft.rfft(np.pad(np.hanning(k) / np.hanning(k).sum(), (0, len(x) - k))), len(x)).clip(0))
    F = np.abs(np.fft.rfft(e - e.mean())) * 2 / len(e) / e.mean(); f = np.fft.rfftfreq(len(e), 1 / SR)
    m = (f > 3) & (f < 45); i = np.argmax(F * m)
    P = np.abs(np.fft.rfft(x)) ** 2; ff = np.fft.rfftfreq(len(x), 1 / SR)
    bands = [0, 60, 120, 250, 500, 1000, 2000, 4000, 22050]
    db = [10 * np.log10(P[(ff >= a) & (ff < b)].sum() / P.sum() + 1e-9) for a, b in zip(bands, bands[1:])]
    seam = abs(x[0] - x[-1]) / np.abs(np.diff(x)).max()
    return f"crest {crest:.2f}  pulsing {np.sqrt((F[m]**2).sum()):.2f} (most {F[i]:.2f} at {f[i]:.0f}/s)  seam {seam:.2f}  dB " + " ".join(f"{d:.0f}" for d in db)
V8 = ([0, 1, 2, 3, 4, 5, 6, 7], [0, 1, 0, 0, 1, 0, 1, 1])
V6 = (list(range(6)), [0, 1, 0, 1, 0, 1]); I4 = (list(range(4)), [0, 0, 0, 0])
warm = lambda hi: [(20, -20), (45, -4), (80, 0), (220, 1), (500, 0), (1000, -3), (2000, -9 + hi), (4000, -20 + hi), (8000, -38), (20000, -70)]
SET = {
 "eight_low": (900, *V8, .10, warm(0), 1), "eight_mid": (2500, *V8, .16, warm(1), 2), "eight_high": (5000, *V8, .16, warm(2), 3),
 "six_low": (1200, *V6, .06, warm(1), 4), "six_mid": (3000, *V6, .08, warm(2), 5), "six_high": (6000, *V6, .08, warm(3), 6),
 "four_low": (1500, *I4, 0, warm(1), 7), "four_mid": (2900, *I4, 0, warm(2), 8), "four_high": (5600, *I4, 0, warm(3), 9),
}
if __name__ == "__main__":
    os.makedirs("out", exist_ok=True)
    for k, (rpm, o, b, mix, tone, seed) in SET.items():
        x = loop(rpm, o, b, mix, tone, seed, 1.5 if k.endswith('low') else 1.1)
        W.write(f"out/{k}.wav", SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
        print(f"{k:11s} {len(x)/SR:.3f}s {judge(x)}")
