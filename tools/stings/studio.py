"""A small studio: plays real recordings of instruments (all CC0) by note and loudness, with an amp for the guitar, a room,
a tape machine and a master bus. Everything is stereo float at 44.1 kHz."""
import numpy as np, soundfile as sf, soxr, glob, os, re, functools
from scipy.signal import fftconvolve, butter, sosfilt, sosfiltfilt, lfilter
SR = 44100
LIB = "/home/claude/ext/samples/"
rng = np.random.default_rng(18)
NOTE = {"c": 0, "db": 1, "c#": 1, "d": 2, "eb": 3, "d#": 3, "e": 4, "f": 5, "gb": 6, "f#": 6, "g": 7, "ab": 8, "g#": 8, "a": 9, "bb": 10, "a#": 10, "b": 11}
def midi(n):
    if isinstance(n, (int, float, np.integer)): return n
    m = re.fullmatch(r"([a-gA-G][#b]?)(-?\d)", n); return NOTE[m[1].lower()] + 12 * (int(m[2]) + 1)
db = lambda x: 10 ** (x / 20)
@functools.lru_cache(maxsize=900)
def load(path):
    x, sr = sf.read(path, dtype="float32", always_2d=True)
    if sr != SR: x = soxr.resample(x, sr, SR)
    if x.shape[1] == 1: x = np.repeat(x, 2, 1)
    # cut the silence before the note
    e = np.abs(x).max(1); top = e.max() or 1; i = int(np.argmax(e > top * .02)); return x[max(0, i - 60):].copy()
def speed(x, r):
    """plays x at speed r (number, or one value per output sample)"""
    if np.isscalar(r):
        if abs(r - 1) < 1e-5: return x
        n = int(len(x) / r); p = np.arange(n) * r
    else: p = np.cumsum(r); p = p[p < len(x) - 2]
    p = p[p < len(x) - 2]; i = p.astype(int); f = (p - i)[:, None]; a, b = x[i], x[i + 1]
    c = x[np.maximum(i - 1, 0)]; d = x[np.minimum(i + 2, len(x) - 1)]    # cubic, so high notes stay clean
    return a + .5 * f * (b - c + f * (2 * c - 5 * a + 4 * b - d + f * (3 * (a - b) + d - c)))
def f0(x):
    """pitch of a recording by autocorrelation"""
    y = x[:, 0][int(.06 * SR):int(.40 * SR)]
    if len(y) < 4000: y = x[:, 0][:12000]
    y = y - y.mean(); n = 1 << (int(np.log2(len(y))) + 2); a = np.fft.irfft(np.abs(np.fft.rfft(y * np.hanning(len(y)), n)) ** 2)[: SR // 24]
    lo = SR // 1400; k = lo + int(np.argmax(a[lo:])); 
    for q in (2, 3, 4):                                # the first strong peak, not a multiple of it
        j = k // q
        if j > lo:
            j2 = j - 4 + int(np.argmax(a[j - 4:j + 5]))
            if a[j2] > .86 * a[k]: k = j2
    if 1 <= k < len(a) - 1:
        u, v, w = a[k - 1:k + 2]; q = u - 2 * v + w; k = k + (float(np.clip(.5 * (u - w) / q, -1, 1)) if abs(q) > 1e-12 else 0)
    return SR / k
def bite(x, ms):
    """cuts a slow start so that the note speaks (half its loudness) after ms"""
    m = np.abs(x).max(1); w = 110; e = np.sqrt(np.array([(m[i:i + 2 * w] ** 2).mean() for i in range(0, min(len(m) - 2 * w, SR // 2), w)])); at = int(np.argmax(e > .5 * e.max())) * w; cut = at - int(ms * SR / 1000)
    if cut <= 0: return x
    y = x[cut:].copy(); r = int(.004 * SR); y[:r] *= (.5 - .5 * np.cos(np.linspace(0, np.pi, r)))[:, None]; return y
class Inst:
    """files: glob or list. key(name) -> midi note. Picks the nearest recorded note, takes turns between recordings.
    tight: the note speaks after this many ms. Several takes of one note use neighbouring recordings, like several people"""
    def __init__(s, files, key, gain=0., tune=True, tone=None, tight=None):
        fs = sorted(glob.glob(LIB + files)) if isinstance(files, str) else files; assert fs, files
        s.map = {}; s.turn = {}; s.gain = db(gain); s.tune = {}; s.tone = tone; s.tight = tight; s.cut = {}
        for f in fs: s.map.setdefault(key(os.path.basename(f)), []).append(f)
        s.fix = tune
    def pick(s, m, take=0):
        ks = sorted(s.map, key=lambda q: (abs(q - m), q)); k = ks[0]
        if take and len(ks) > 1 and abs(ks[1] - m) < 5: k = ks[1]
        l = s.map[k]; i = s.turn.get(k, int(rng.integers(len(l)))); s.turn[k] = i + 1; return k, l[i % len(l)]
    def off(s, k, f):
        if f not in s.tune:
            got = 69 + 12 * np.log2(f0(load(f)) / 440); e = got - k; e -= 12 * round(e / 12); s.tune[f] = e if abs(e) < .8 else 0
        return s.tune[f]
    def note(s, n, dur=None, vel=1., rel=.06, cents=0, bend=None, detune=True, take=0):
        """dur None: the whole recording. bend: list of (seconds, semitones)"""
        m = midi(n); k, f = s.pick(m, take); x = load(f)
        if s.tight is not None:
            if f not in s.cut: s.cut[f] = bite(x, s.tight)
            x = s.cut[f]
        semis = m - k - (s.off(k, f) if s.fix else 0) + cents / 100 + (rng.normal(0, .025) if detune else 0)
        if bend:
            n_ = int(((dur or 3) + rel) * SR) + 1; t = np.arange(n_) / SR; b = np.interp(t, [q[0] for q in bend], [q[1] for q in bend]); x = speed(x, 2 ** ((semis + b) / 12))
        else: x = speed(x, 2 ** (semis / 12))
        if dur is not None:
            n_ = min(len(x), int((dur + rel) * SR)); x = x[:n_].copy(); r = min(int(rel * SR), n_)
            if r > 1: x[-r:] *= (.5 + .5 * np.cos(np.linspace(0, np.pi, r)))[:, None]
        x = x * (vel * s.gain)
        return s.tone(x) if s.tone else x
class Hit:
    """unpitched things: takes turns between recordings, can mix several microphones"""
    def __init__(s, names, mics=(("", 0),), gain=0.):
        s.names, s.mics, s.gain, s.i = names, mics, db(gain), int(rng.integers(8))
    def play(s, vel=1., pitch=1., dur=None, rel=.05, which=None):
        n = s.names[(which if which is not None else s.i) % len(s.names)]; s.i += 1; out = None
        for mic, g in s.mics:
            p = LIB + n.replace("{m}", mic); x, sr = sf.read(p, dtype="float32", always_2d=True) if (p not in RAW) else RAW[p]
            RAW[p] = (x, sr); x = x if sr == SR else soxr.resample(x, sr, SR); x = np.repeat(x, 2, 1) if x.shape[1] == 1 else x; x = x * db(g)
            if out is None: out = x.copy()
            else:
                if len(x) > len(out): out = np.pad(out, ((0, len(x) - len(out)), (0, 0)))
                out[:len(x)] += x
        e = np.abs(out).max(1); i = int(np.argmax(e > e.max() * .02)); out = speed(out[max(0, i - 50):], pitch)
        if dur is not None: k = min(len(out), int((dur + rel) * SR)); out = out[:k].copy(); r = min(int(rel * SR), k); out[-r:] *= (.5 + .5 * np.cos(np.linspace(0, np.pi, r)))[:, None]
        return out * vel * s.gain
RAW = {}
# --------------------------------------------------------------- processing
def sos(kind, f, order=2): return butter(order, np.array(f) / (SR / 2), kind, output="sos")
def hp(x, f, o=2): return sosfilt(sos("highpass", f, o), x, axis=0).astype(np.float32)
def lp(x, f, o=2): return sosfilt(sos("lowpass", f, o), x, axis=0).astype(np.float32)
def peak(x, f, g, q=1.):
    A = db(g / 2); w = 2 * np.pi * f / SR; a = np.sin(w) / (2 * q); b = [1 + a * A, -2 * np.cos(w), 1 - a * A]; c = [1 + a / A, -2 * np.cos(w), 1 - a / A]; return lfilter(np.array(b) / c[0], np.array(c) / c[0], x, axis=0).astype(np.float32)
def shelf(x, f, g, high=True):
    A = db(g / 2); w = 2 * np.pi * f / SR; cw = np.cos(w); al = np.sin(w) / 2 * np.sqrt(2); s = 1 if high else -1; r = 2 * np.sqrt(A) * al
    b = [A * ((A + 1) + s * (A - 1) * cw + r), -2 * s * A * ((A - 1) + s * (A + 1) * cw), A * ((A + 1) + s * (A - 1) * cw - r)]
    a = [(A + 1) - s * (A - 1) * cw + r, 2 * s * ((A - 1) - s * (A + 1) * cw), (A + 1) - s * (A - 1) * cw - r]
    return lfilter(np.array(b) / a[0], np.array(a) / a[0], x, axis=0).astype(np.float32)
def drive(x, g, mix=1.): y = np.tanh(x * g) / np.tanh(g) if g > 1e-3 else x; return x * (1 - mix) + y * mix
def pan(x, p):  # -1 left .. 1 right, equal power
    a = (p + 1) * np.pi / 4; m = x.mean(1); return np.stack([m * np.cos(a), m * np.sin(a)], 1) * np.sqrt(2) * .5 + x * .5 * np.array([min(1, 1 - p), min(1, 1 + p)])
def comp(x, thr=-18, ratio=3., att=.005, rel=.09, make=0., knee=6):
    lev = np.abs(x).max(1); a, r = np.exp(-1 / (att * SR)), np.exp(-1 / (rel * SR)); env = follow(lev, a, r); l = 20 * np.log10(env + 1e-9); o = l - thr
    g = np.where(o <= -knee / 2, 0, np.where(o >= knee / 2, o, (o + knee / 2) ** 2 / (2 * knee))) * (1 / ratio - 1); return x * db(g + make)[:, None]
try:
    import numba
    @numba.njit(cache=True)
    def follow(v, a, r):
        o = np.empty_like(v); e = 0.
        for i in range(len(v)): c = a if v[i] > e else r; e = c * e + (1 - c) * v[i]; o[i] = e
        return o
    @numba.njit(cache=True)
    def svf(x, fc, q, sr):   # band pass that moves: the wah
        o = np.empty_like(x); lo = 0.; ba = 0.
        for i in range(len(x)):
            f = 2 * np.sin(np.pi * min(fc[i], sr / 7) / sr)
            for _ in range(2): lo += .5 * f * ba; hi = x[i] - lo - q * ba; ba += .5 * f * hi
            o[i] = ba
        return o
except ImportError: raise
def slam(x, mix=.45):
    y = comp(x, -34, 8, .004, .11, 0, 4); y = drive(y / (np.abs(y).max() + 1e-6), 2.2); y = shelf(peak(y, 90, 3, .8), 7000, 3); return x + y * (mix * np.abs(x).max())
def duck(x, by, depth=.35, rel=.09):
    """x gives way whenever `by` plays"""
    e = follow(np.abs(by).max(1), np.exp(-1 / (.002 * SR)), np.exp(-1 / (rel * SR))); return x * (1 - depth * np.minimum(1, e / (e.max() + 1e-6) * 1.4))[:, None]
def widen(x, k=1.3): m = x.mean(1, keepdims=True); return m + (x - m) * k
def wah(x, curve, q=.32, dry=.18):
    """curve: list of (seconds, Hz)"""
    t = np.arange(len(x)) / SR; fc = np.exp(np.interp(t, [c[0] for c in curve], np.log([c[1] for c in curve]))); m = x.mean(1).astype(np.float64); y = svf(m, fc, q, SR); return np.stack([y, y], 1).astype(np.float32) * .9 + x * dry
def amp(x, g=3.):  # a small combo: drive, then a speaker that has no lows and no highs
    y = hp(x, 90); y = peak(y, 750, 4, .8); y = drive(y / (np.abs(y).max() + 1e-6) * .9, g); y = lp(lp(y, 4600), 6000); return peak(hp(y, 110), 2300, 3, 1.).astype(np.float32)
def room(kind="stage"):
    if kind in ROOMS: return ROOMS[kind]
    T, pre, hi, bright = dict(stage=(1.15, .014, 5200, .9), plate=(1.9, .008, 8500, 1.2), cell=(2.6, .022, 2600, .7), small=(.45, .006, 6000, 1.))[kind]
    n = int(T * 1.3 * SR); t = np.arange(n) / SR; r = np.random.default_rng(5); ir = np.zeros((n, 2), np.float64)
    for lo_, hi_, k in ((150, 500, 1.15), (500, 1600, 1.), (1600, 4200, .72), (4200, 11000, .42)):   # highs die first
        z = sosfilt(butter(2, [lo_ / (SR / 2), min(hi_, SR * .45) / (SR / 2)], "band", output="sos"), r.normal(size=(n, 2)), axis=0); ir += z * np.exp(-6.9 * t / (T * k))[:, None] * (bright if lo_ > 1500 else 1)
    ir = lp(ir.astype(np.float32), hi); ir[: int(.004 * SR)] *= np.linspace(0, 1, int(.004 * SR))[:, None]
    for i in range(9): d = int(r.uniform(.005, .045) * SR); ir[d] += r.uniform(-1, 1, 2) * 9 * np.exp(-d / SR * 30)
    ir = np.pad(ir, ((int(pre * SR), 0), (0, 0))); ROOMS[kind] = ir / np.sqrt((ir ** 2).sum(0)).mean(); return ROOMS[kind]
ROOMS = {}
def wet(x, kind="stage", low=180):
    ir = room(kind); y = hp(x, low); return np.stack([fftconvolve(y[:, c], ir[:, c]) for c in (0, 1)], 1).astype(np.float32)
class Mix:
    def __init__(s, secs): s.n = int(secs * SR); s.bus = {}
    def add(s, bus, t, x, g=0., p=None):
        b = s.bus.setdefault(bus, np.zeros((s.n, 2), np.float32)); i = int(round(t * SR)); x = x if p is None else pan(x, p)
        if i < 0: x = x[-i:]; i = 0
        k = min(len(x), s.n - i)
        if k > 0: b[i:i + k] += (x[:k] * db(g)).astype(np.float32)
    def get(s, bus): return s.bus.get(bus, np.zeros((s.n, 2), np.float32))
def loud(x):
    """integrated loudness, ITU-R BS.1770"""
    y = shelf(x, 1500, 4.0); y = hp(y, 38, 2); w = int(.4 * SR); h = w // 4; p = np.array([(y[i:i + w] ** 2).mean(0).sum() for i in range(0, max(1, len(y) - w), h)]) + 1e-12; l = -.691 + 10 * np.log10(p); a = l > -70
    if not a.any(): return -70
    g = -.691 + 10 * np.log10(p[a].mean()) - 10; b = l > g; return -.691 + 10 * np.log10(p[b].mean())
def limit(x, ceil=-1.):
    c = db(ceil); look = int(.004 * SR); e = np.abs(x).max(1); e = np.maximum.reduce([np.roll(e, -k) for k in range(0, look, 8)]); g = np.minimum(1, c / (e + 1e-9)); a, r = np.exp(-1 / (.0008 * SR)), np.exp(-1 / (.07 * SR)); red = follow(1 - g, a, r); return np.clip(x * (1 - red)[:, None], -c, c)
def master(x, lufs=-14., air=1.5, fade=.25, glue=True):
    x = hp(x, 28)
    if glue: x = comp(x, -16, 2.2, .012, .12, 1.5); x = drive(x, .55, .5)
    if glue: x = shelf(peak(shelf(x, 110, -2.2, False), 3200, 1.6, .7), 9000, air + .8)     # leaves room for engines, stays clear on a phone
    else: x = shelf(x, 9000, air)
    for _ in range(3): x = x * db(lufs - loud(x)); x = limit(x)
    n = int(fade * SR); x[-n:] *= (.5 + .5 * np.cos(np.linspace(0, np.pi, n)))[:, None]; x[:40] *= np.linspace(0, 1, 40)[:, None]
    return x.astype(np.float32)
def trim(x, floor=-58):
    e = np.abs(x).max(1); w = 441; e = np.array([e[i:i + w].max() for i in range(0, len(e), w)]); k = np.nonzero(e > db(floor))[0]; return x[: min(len(x), (k[-1] + 2) * w)] if len(k) else x
