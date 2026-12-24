"""The engines of Crime County. Every one is described by its real parts: cylinders, firing order, pipes, mufflers."""
import numpy as np, subprocess, sys, os, scipy.signal as S, scipy.io.wavfile as W
from concurrent.futures import ThreadPoolExecutor
SR = 44100
I4 = dict(N=4, banks=1, order=[0, 540, 180, 360], bankof=[0] * 4)
I6 = dict(N=6, banks=1, order=[0, 480, 240, 600, 120, 360], bankof=[0] * 6)
F6 = dict(N=6, banks=2, order=[0, 240, 480, 360, 600, 120], bankof=[0, 0, 0, 1, 1, 1])
V8 = dict(N=8, banks=2, order=[0, 630, 270, 180, 450, 360, 540, 90], bankof=[0, 1, 0, 1, 0, 1, 0, 1])     # the lumpy one: 90 degrees of crank between its throws
FP = dict(N=8, banks=2, order=[0, 540, 180, 360, 450, 270, 630, 90], bankof=[0, 0, 0, 0, 1, 1, 1, 1])     # flat crank: two screaming fours
V12 = dict(N=12, banks=2, order=[0, 240, 480, 120, 600, 360, 420, 660, 180, 540, 300, 60], bankof=[0] * 6 + [1] * 6)
def pipes(n, base, spread, seed): r = np.random.default_rng(seed); return list(np.round(base + r.uniform(-spread, spread, n), 3))
ENGINES = {
 # small and honest: the hatchback and the van
 "four": dict(I4, bore=.079, stroke=.0815, cr=10.5, dv=.029, di=.033, vl=.0085, evo=132, evc=370, ivo=352, ivc=586, plen=pipes(4, .38, .05, 1), pd=.036, colv=5e-4, len1=2.1, d1=.047, mufl=.5, mufd=.17, mufs=.14, len2=.4, d2=.044, runl=.34, rund=.034, plv=.003, thr=.052, duct=.5,
   _idle=800, _red=6400, _on=[1600, 2400, 3500, 5000, 6200], _off=[1900, 3200, 5000], _in=-15, _block=-22),
 # sports four, open pipe, long cams: the drift car
 "sport4": dict(I4, bore=.087, stroke=.084, cr=11.5, dv=.032, di=.036, vl=.0112, evo=122, evc=384, ivo=338, ivc=598, plen=pipes(4, .66, .03, 2), pd=.042, colv=4e-4, len1=1.9, d1=.060, mufl=.38, mufd=.105, mufs=.05, len2=.3, d2=.062, runl=.27, rund=.042, plv=.003, thr=.065, duct=.35,
   _idle=950, _red=8000, _on=[1900, 2900, 4200, 5900, 7600], _off=[2200, 3800, 6000], _in=-10, _block=-24),
 # turbo straight six, well behaved
 "six": dict(I6, bore=.084, stroke=.09, cr=10.2, dv=.031, di=.034, vl=.0095, evo=134, evc=368, ivo=354, ivc=582, plen=pipes(6, .30, .04, 3), pd=.038, colv=4e-4, turbine=8.5e-4, boost=1.6, len1=2.2, d1=.070, mufl=.5, mufd=.17, mufs=.12, len2=.5, d2=.062, runl=.3, rund=.038, plv=.005, thr=.075,
   _idle=750, _red=6900, _on=[1500, 2300, 3400, 4800, 6500], _off=[1800, 3100, 5000], _in=-60, _block=-24),
 # rally six: two turbos and a pipe as thick as an arm
 "rally6": dict(I6, bore=.087, stroke=.078, cr=9.2, dv=.032, di=.0355, vl=.0108, evo=124, evc=380, ivo=342, ivc=594, plen=pipes(6, .42, .09, 4), pd=.042, colv=3.5e-4, turbine=1.25e-3, boost=1.9, len1=1.7, d1=.080, mufl=.36, mufd=.12, mufs=.04, len2=.25, d2=.085, runl=.25, rund=.042, plv=.006, thr=.085,
   _idle=950, _red=8000, _on=[1900, 2900, 4300, 6000, 7700], _off=[2200, 3800, 6000], _in=-60, _block=-26),
 # flat six in the back: short pipes, high revs, a howl
 "flat6": dict(F6, bore=.102, stroke=.0815, cr=12.8, dv=.035, di=.041, vl=.0122, evo=122, evc=386, ivo=336, ivc=600, plen=pipes(6, .46, .03, 5), pd=.044, colv=3e-4, len1=.7, d1=.060, mufl=.34, mufd=.15, mufs=.06, len2=.28, d2=.062, xp=6e-4, runl=.24, rund=.046, plv=.006, thr=.082, duct=.3,
   _far=0.8, _late=0.0011, _idle=900, _red=8700, _on=[1800, 2800, 4200, 6100, 8300], _off=[2200, 3900, 6300], _in=-8, _block=-25),
 # an old soft V8 under a big hood
 "cruiser8": dict(V8, bore=.0965, stroke=.092, cr=9.6, dv=.034, di=.043, vl=.0098, evo=130, evc=374, ivo=350, ivc=588, plen=pipes(8, .40, .10, 6), pd=.040, colv=6e-4, len1=2.0, d1=.056, mufl=.55, mufd=.17, mufs=.14, len2=.7, d2=.052, xp=5e-4, runl=.34, rund=.041, plv=.005, thr=.075, duct=.45,
   _far=0.62, _late=0.0021, _idle=650, _red=5600, _on=[1200, 1900, 2800, 4000, 5400], _off=[1500, 2600, 4200], _in=-14, _block=-26),
 # muscle: long headers, long cams, straight pipes
 "muscle8": dict(V8, bore=.1035, stroke=.092, cr=11, dv=.041, di=.054, vl=.0142, evo=116, evc=392, ivo=334, ivc=604, plen=pipes(8, .78, .07, 7), pd=.047, colv=4.5e-4, len1=1.5, d1=.070, mufl=.40, mufd=.125, mufs=.05, len2=.6, d2=.070, xp=2e-4, runl=.26, rund=.050, plv=.008, thr=.095, duct=.3,
   _far=0.55, _late=0.0024, _idle=750, _red=6600, _on=[1400, 2200, 3300, 4700, 6300], _off=[1700, 3000, 4800], _in=-11, _block=-27),
 # twice that: a blower on top and nearly nothing in the pipes
 "blown8": dict(V8, bore=.108, stroke=.0955, cr=9.4, dv=.043, di=.056, vl=.0152, evo=112, evc=394, ivo=336, ivc=606, plen=pipes(8, .62, .10, 8), pd=.050, colv=4e-4, boost=1.75, len1=.9, d1=.076, mufl=.25, mufd=.095, mufs=.03, len2=.4, d2=.078, runl=.2, rund=.052, plv=.007, thr=.12,
   _far=0.5, _late=0.0026, _idle=850, _red=6800, _on=[1500, 2300, 3400, 4800, 6500], _off=[1800, 3100, 5000], _in=-60, _block=-27),
 # Italian: a flat crank V8 that revs to nine thousand
 "italian8": dict(FP, bore=.094, stroke=.081, cr=12.5, dv=.033, di=.0385, vl=.0118, evo=120, evc=388, ivo=334, ivc=602, plen=pipes(8, .58, .015, 9), pd=.042, colv=3e-4, len1=.8, d1=.063, mufl=.32, mufd=.13, mufs=.04, len2=.3, d2=.066, xp=4e-4, runl=.2, rund=.044, plv=.007, thr=.09, duct=.25,
   _far=0.85, _late=0.0008, _idle=1000, _red=8900, _on=[2000, 3100, 4600, 6500, 8600], _off=[2400, 4200, 6700], _in=-9, _block=-27),
 # twelve cylinders, only ever heard at night
 "twelve": dict(V12, bore=.095, stroke=.0764, cr=11.8, dv=.032, di=.038, vl=.0112, evo=122, evc=384, ivo=338, ivc=598, plen=pipes(12, .52, .03, 10), pd=.040, colv=3.5e-4, len1=.9, d1=.066, mufl=.34, mufd=.14, mufs=.05, len2=.3, d2=.068, xp=3e-4, runl=.22, rund=.043, plv=.009, thr=.10, duct=.28,
   _far=0.85, _late=0.0009, _idle=900, _red=8500, _on=[1800, 2800, 4200, 6000, 8100], _off=[2200, 3900, 6300], _in=-10, _block=-28),
 # a truck: big, slow, under pressure, and it knocks
 "diesel": dict(I6, bore=.107, stroke=.124, cr=17, diesel=1, dv=.034, di=.038, vl=.0100, evo=132, evc=370, ivo=350, ivc=585, plen=pipes(6, .34, .06, 11), pd=.044, colv=6e-4, turbine=1.0e-3, boost=2.3, len1=2.2, d1=.092, mufl=.7, mufd=.22, mufs=.12, len2=1.2, d2=.100, runl=.3, rund=.048, plv=.006, thr=.10,
   _idle=650, _red=3000, _on=[950, 1300, 1750, 2300, 2850], _off=[1100, 1700, 2500], _in=-60, _block=-9),
}
def sim(p, rpm, load, secs, warm, seed, loop=0, **more):
    q = {k: v for k, v in p.items() if k[0] != "_"}; q.update(rpm=rpm, load=load, secs=secs, warm=warm, seed=seed, loop=loop); q.update(more)
    # the number of cylinders has to come first, the lists depend on it
    t = f"N {q.pop('N')}\n" + "\n".join(f"{k} " + (" ".join(map(str, v)) if isinstance(v, (list, tuple)) else str(v)) for k, v in q.items())
    r = subprocess.run(["./gas"], input=t.encode(), capture_output=True)
    if r.returncode: raise RuntimeError(r.stderr.decode())
    return np.frombuffer(r.stdout, np.float32).reshape(-1, 4).astype(float)
db = lambda x: 10 ** (x / 20)
rms = lambda x: np.sqrt((x ** 2).mean())
def delay(x, s):
    n = int(s * SR); return np.concatenate([np.zeros(n), x[:len(x) - n]]) if n else x
def mic(x):
    """from the mouth of the pipe to a microphone a few steps away, off to the side: high notes leave the pipe as a beam and miss it"""
    b, a = S.butter(1, 430 / (SR / 2)); x = S.lfilter(b, a, x)
    b, a = S.butter(1, 11000 / (SR / 2)); x = S.lfilter(b, a, x)
    b, a = S.butter(2, 42 / (SR / 2), "high"); return S.lfilter(b, a, x)
def place(x):
    """the road under it and what stands around: the same sound again a moment later"""
    y = x.copy()
    for t, g, lp in ((.0021, .42, 3000), (.0067, -.16, 2200), (.0113, .13, 1800), (.0189, -.09, 1400), (.0271, .07, 1200), (.0392, .05, 900)):
        b, a = S.butter(1, lp / (SR / 2)); y += g * delay(S.lfilter(b, a, x), t)
    return y
def edge(raw, seed, crisp=.30, breath=.17):
    """what a pipe does to a strong pulse: its front gets steep, and gas rushes out with it. Tones first, breath second"""
    e = raw / rms(raw); f = SR / 2
    s = np.tanh(1.7 * e + .45) - np.tanh(.45); s = s + .5 * np.sign(e) * np.abs(e) ** 1.7
    b, a = S.butter(1, 900 / f, "high"); s = S.lfilter(b, a, S.lfilter(b, a, s)); b, a = S.butter(1, 5200 / f); s = S.lfilter(b, a, s)
    b, a = S.butter(2, 900 / f); env = np.maximum(S.lfilter(b, a, np.maximum(e, 0)), 0) ** 1.6; env = env / env.mean()
    r = np.random.default_rng(seed + 5).normal(0, 1, len(e)); b, a = S.butter(1, [1100 / f, 6000 / f], "band"); r = S.lfilter(b, a, r)
    return s / rms(s) * crisp + r * env / rms(r * env) * breath
def render(name, rpm, load, idle=False, secs=2.1, seed=1):
    p = ENGINES[name]; cyc = 120 / rpm; n = max(8, round(secs / cyc)); T = n * cyc; fade = max(2, round(.12 / cyc)) * cyc
    more = dict(cov=.09 if idle else .03, jit=2 if idle else .9, wob=.004 if idle else .0012, turb=.02, hiss=.02)
    if load < .2 and not idle: more.update(cov=.12, jit=3)
    x = sim(p, rpm, load, T + fade + .02, .75, seed, T, **more)
    x = x - x.mean(0)
    hard = .55 if idle else .6 if load < .5 else 1
    side = lambda c, q: (lambda m: m + edge(x[:, c], seed + q, .34 * hard, .15 * hard) * rms(m))(mic(x[:, c]))
    ex = side(0, 0) + (p.get("_far", .8) * delay(side(1, 9), p.get("_late", .0012)) if p["banks"] == 2 else 0)
    k = rms(ex)
    y = ex
    if p["_in"] > -50 and load > .3:
        i = x[:, 2]; b, a = S.butter(1, 700 / (SR / 2)); i = S.lfilter(b, a, i); b, a = S.butter(2, 90 / (SR / 2), "high"); i = S.lfilter(b, a, i); y = y + i / rms(i) * k * db(p["_in"])
    b = x[:, 3]; bb, ba = S.butter(2, 350 / (SR / 2), "high"); b = S.lfilter(bb, ba, b); y = y + b / rms(b) * k * db(p["_block"] + (13 if idle else 7 if rpm < p["_idle"] * 2.4 else 0))
    # belts, fan and air: always there, only heard when the engine is quiet
    r = np.random.default_rng(seed + 77); a_ = r.normal(0, 1, len(y)); bb, ba = S.butter(1, [420 / (SR / 2), 2600 / (SR / 2)], "band"); a_ = S.lfilter(bb, ba, a_); y = y + a_ / rms(a_) * k * db(-19 if idle else -34)
    y = place(y)
    N = int(round(T * SR)); F = int(fade * SR); y = y[-(N + F):] if len(y) >= N + F else y
    w = np.linspace(0, 1, F); out = y[:N].copy(); out[:F] = y[:F] * w + y[N:N + F] * (1 - w)
    return out
def kweight(x):
    b, a = S.butter(2, 60 / (SR / 2), "high"); y = S.lfilter(b, a, np.concatenate([x, x])); f = 1500 / (SR / 2)
    b, a = S.butter(1, f, "high"); y = y + S.lfilter(b, a, y) * .58; return y[len(x):]
# what the octaves from 31 Hz to 16 kHz look like in real recordings of cars, under power and rolling
REAL = {"on": [-27, -13, -7, -6, -8, -8.5, -10.5, -15, -21, -33], "off": [-26, -11, -5, -6, -9, -12, -17, -24, -32, -46], "idle": [-22, -8, -5, -9, -11, -13, -15, -20, -27, -40]}
def master(x, how):
    """moves the balance halfway to that, never by much, and without touching the ends of the loop (it is all circular)"""
    n = len(x); f = np.fft.rfftfreq(n, 1 / SR); X = np.fft.rfft(x); c = 31.25 * 2. ** np.arange(10); goal = np.array(REAL[how], float)
    for _ in range(3):
        P = np.abs(X) ** 2; k = np.floor(np.log2(np.maximum(f, 16) / 31.25) + .5); a = P[1:].sum()
        have = np.array([10 * np.log10(P[k == i].sum() / a + 1e-9) for i in range(10)]); g = np.clip((goal - have) * .55, -8, 7)
        g = np.convolve(np.r_[g[0], g, g[-1]], [.22, .56, .22], "valid") * .5
        X = X * 10 ** (np.interp(np.log2(np.maximum(f, 16)), np.log2(c), g) / 20)
    return np.fft.irfft(X, n)
def level(x, target=.11):
    x = x / rms(kweight(x)) * target
    # only the tallest peaks are rounded off
    t = .62; over = np.abs(x) > t; x = np.where(over, np.sign(x) * (t + (1 - t) * np.tanh((np.abs(x) - t) / (1 - t))), x); return x
