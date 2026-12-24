"""Bakes every engine into one sound file: idle, then five loops under power, then three rolling. Before and after each loop
there is a bit more of the same loop, so a player that is a few milliseconds late never hits an edge."""
import json, sys, os, subprocess, time
from garage import *; from look import bands
GUARD = .16
def one(a):
    n, tag, rpm, load, idle = a; how = "idle" if idle else "on" if load > .5 else "off"
    x = level(master(render(n, rpm, load, idle, secs=2.4 if idle else 2.0, seed=1 + hash_(n + tag)), how)); return a, x
def hash_(s): return sum((i + 3) * ord(c) for i, c in enumerate(s)) % 97
def whine(kind):
    n = int(2.4 * SR); t = np.arange(n) / SR; r = np.random.default_rng(3); q = lambda hz: round(hz * 2.4) / 2.4; x = np.zeros(n)
    if kind == "turbo":     # a wheel spinning at a hundred thousand revs: a thin whistle inside a rush of air
        wob = .010 * np.sin(2 * np.pi * q(2.9) * t) + .006 * np.sin(2 * np.pi * q(7.1) * t + 1)
        for hz, a in ((3000, .5), (3018, .28), (6010, .10)): x += a * np.sin(2 * np.pi * q(hz) * t + wob * 60 + r.uniform(0, 6))
        band, na = ((1500, 0), (2600, 14), (3300, 14), (5000, 4), (9000, -4)), .55
    elif kind == "blower":  # two screws that push air: a chord that climbs with the engine
        for hz, a in ((600, .55), (1200, 1), (1203, .5), (1800, .42), (2400, .5), (3600, .22), (4800, .1)): x += a * np.sin(2 * np.pi * q(hz) * t + r.uniform(0, 6) + .25 * np.sin(2 * np.pi * q(11) * t))
        band, na = ((300, 0), (1200, 10), (2600, 8), (6000, 0)), .30
    else:                   # electric: the motor, its gear, and the electronics that feed it
        for hz, a in ((112, .5), (224, .9), (225.2, .4), (336, .5), (448, .55), (672, .34), (896, .30), (899, .2), (1344, .16), (1792, .11), (2690, .05), (3584, .035)): x += a * np.sin(2 * np.pi * q(hz) * t + r.uniform(0, 6) + .12 * np.sin(2 * np.pi * q(5) * t + hz))
        band, na = ((80, 6), (400, 8), (1500, 4), (5000, -4)), .35
    f = np.fft.rfftfreq(n, 1 / SR); fx, d = zip(*band); s = np.interp(np.log2(np.maximum(f, 20)), np.log2(fx), d); z = np.fft.irfft(np.fft.rfft(r.normal(0, 1, n)) * 10 ** (s / 20) * (f > 60) * (f < 14000), n)
    return level(x / rms(x) + z / rms(z) * na, .10)
def write(name, y):
    W.write(f"pack/{name}.wav", SR, (np.clip(y, -1, 1) * 32767).astype(np.int16)); subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", f"pack/{name}.wav", "-c:a", "libvorbis", "-q:a", "7", f"pack/{name}.ogg"], check=True)
def pack(loops):
    at, out, info = 0, [], []; g = int(GUARD * SR)
    for tag, rpm, load, x in loops:
        y = np.concatenate([x[-g:], x, x[:g]]); w = np.linspace(0, 1, 400); y[:400] *= w; y[-400:] *= w[::-1]; out.append(y)
        info.append(dict(tag=tag, rpm=rpm, load=load, start=round((at + g) / SR, 5), stop=round((at + g + len(x)) / SR, 5))); at += len(y)
    return np.concatenate(out), info
if __name__ == "__main__":
    os.makedirs("pack", exist_ok=True); names = sys.argv[1].split(",") if len(sys.argv) > 1 else list(ENGINES)
    book = json.load(open("pack/engines.json")) if os.path.exists("pack/engines.json") else {}
    jobs = []
    for n in names:
        p = ENGINES[n]; jobs.append((n, "idle", p["_idle"], .06, True)); jobs += [(n, f"on{r}", r, 1, False) for r in p["_on"]] + [(n, f"off{r}", r, .1, False) for r in p["_off"]]
    got = {}; t0 = time.time()
    with ThreadPoolExecutor(2) as ex:
        for a, x in ex.map(one, jobs):
            got.setdefault(a[0], []).append((a[1], a[2], a[3], x)); print(f"{time.time()-t0:5.0f}s {a[0]:9s} {a[1]:8s} {len(x)/SR:.2f}s {bands(x)} crest {abs(x).max()/rms(x):.1f}", flush=True)
            if len(got[a[0]]) == 9:
                y, info = pack(got.pop(a[0])); write(a[0], y); book[a[0]] = dict(idle=ENGINES[a[0]]["_idle"], red=ENGINES[a[0]]["_red"], loops=info, secs=round(len(y) / SR, 2)); json.dump(book, open("pack/engines.json", "w"), indent=1)
    for k in ("turbo", "blower", "volt"):
        y, info = pack([(k, 3000, 1, whine(k))]); write(k, y); book[k] = dict(loops=info, secs=round(len(y) / SR, 2))
    json.dump(book, open("pack/engines.json", "w"), indent=1); print("done", round(time.time() - t0), "s")
