"""Plays a pull from a standstill with every engine, the way the game mixes it (same gearbox, same blending), into one file."""
import json, numpy as np, scipy.io.wavfile as W, subprocess, re
SR = 44100; FPS = 120; dt = 1 / FPS
book = json.load(open("pack/engines.json"))
src = open("/home/claude/crime-roblox-game/src/shared/Motors.luau").read(); gears = open("/home/claude/crime-roblox-game/src/shared/Gears.luau").read(); cars = open("/home/claude/crime-roblox-game/src/shared/Cars.luau").read(); tab = open("/home/claude/crime-roblox-game/src/client/Modules/EngineLoops.luau").read()
KIND = {m[1]: dict(ends=[float(x) for x in m[2].split(",")], time=float(m[3]), dip=float(m[4]), blip=float(m[5])) for m in re.finditer(r"\t(\w+) = \{ ends = \{ ([^}]*) \}, time = ([\d.]+), dip = ([\d.]+), blip = ([\d.]+) \}", gears)}
MOTOR = {m[1]: dict(engine=m[2], tune=float(m[3]), box=m[4], loud=float(m[5]), extra=(re.search(r'extra = "(\w+)"', m[0]) or [None, None])[1]) for m in re.finditer(r'\t(\w+) = \{ engine = "(\w+)", tune = ([\d.]+), box = "(\w+)", loud = ([\d.]+).*', src)}
LOUD = {m[1]: float(m[2]) for m in re.finditer(r"\t(\w+) = \{\n\t\tid = \d+, low = \d+, red = \d+, loud = ([\d.]+)", tab)}
STAT = {m[1]: (float(m[2]), float(m[3])) for m in re.finditer(r"\t(\w+) = \{ brand.*?top = ([\d.]+), zero = ([\d.]+)", cars)}
def drive(car, secs=11.5):
    top, zero = STAT[car]; k = KIND[MOTOR[car]["box"]]; ends = k["ends"]; v = 0; g, rpm, wait, t, bite, long, frm, up = 1, 0, 0, None, 0, .2, 0, True; load = 0; out = []
    for i in range(int(secs * FPS)):
        s = i * dt; gas = 1 if .8 < s < secs - 3 or secs - 1.6 < s < secs - .9 else 0; ratio = v / top; bitten = 0; pull = 1; wait -= dt
        if wait <= 0:
            if g < len(ends) and ratio > ends[g - 1]: g += 1; wait = .7 + k["time"]; t, long, frm, up = 0, k["time"], rpm, True
            elif g > 1 and ratio < ends[g - 2] * .78: g -= 1; wait = .42; t, long, frm, up = 0, max(k["time"] * .7, .16), rpm, False
        want = min(max(ratio / ends[g - 1], 0), 1)
        if g == 1: want = max(want, .26 * gas)
        bite = max(0, bite - dt / .22)
        if t is not None:
            t += dt; x = min(t / long, 1); rpm = frm + (want - frm) * x * x * (3 - 2 * x)
            pull = 1 - k["dip"] * min(1, x / .14, (1 - x) / .2) if up else max(k["blip"], 1 - x)
            if x >= 1: t, pull = None, 1; bite = gas if up else 0
        else: rpm += (want - rpm) * min(1, dt * (5 if g == 1 and want < .3 else 13))
        a = 60 / zero * 1.35 * max(0, 1 - ratio ** 1.6) * gas * (.45 + .55 * pull) - (0 if gas else 12 + v * .09); v = max(0, v + a * dt)
        load += (gas * pull - load) * min(1, dt * (34 if pull < 1 else 11)); out.append((rpm, load, bite, v, g))
    return np.array(out)
def play(car):
    m = MOTOR[car]; b = book[m["engine"]]; x = W.read(f"pack/{m['engine']}.wav")[1] / 32768; D = drive(car); n = int(len(D) / FPS * SR); tt = np.arange(n) / SR * FPS
    f = lambda c: np.interp(tt, np.arange(len(D)), D[:, c]); rpm, load, bite = f(0), f(1), f(2)
    L = {l["tag"]: (x[int(round(l["start"] * SR)):int(round(l["stop"] * SR))], l["rpm"], l["load"]) for l in b["loops"]}; low, red = b.get("idle", 900), b.get("red", 6600); revs = (low + (red - low) * np.clip(rpm, 0, 1.02)) * m["tune"]
    y = np.zeros(n); allv = LOUD[m["engine"]] * m["loud"]
    def blend(tags, loud):
        nonlocal y; X = np.log(revs); r = [L[t][1] for t in tags]
        for i, t in enumerate(tags):
            w = np.ones(n)
            if i: w = np.sin(np.clip((X - np.log(r[i-1])) / (np.log(r[i]) - np.log(r[i-1])) * 1.7 - .35, 0, 1) * np.pi / 2)
            if i < len(tags) - 1: w = w * np.cos(np.clip((X - np.log(r[i])) / (np.log(r[i+1]) - np.log(r[i])) * 1.7 - .35, 0, 1) * np.pi / 2)
            if w.max() < 1e-4: continue
            s = L[t][0]; ph = np.cumsum(np.clip(revs / r[i], .4, 2.4)) % len(s); j = ph.astype(int); fr = ph - j; y += (s[j] * (1 - fr) + s[(j + 1) % len(s)] * fr) * w * loud
    if m["engine"] == "volt": blend(["volt"], allv * (.12 + .88 * np.minimum(rpm * 3, 1)) * (.35 + .65 * load))
    else:
        on = ["idle"] + [t for t in L if t.startswith("on")]; off = ["idle"] + [t for t in L if t.startswith("off")]
        blend(on, allv * np.sin(load * np.pi / 2) * (.5 + .5 * rpm) * (1 + .22 * bite)); blend(off, allv * np.cos(load * np.pi / 2) * (.34 + .2 * rpm))
    if m["extra"]:
        e = book[m["extra"]]["loops"][0]; z = W.read(f"pack/{m['extra']}.wav")[1] / 32768; z = z[int(e["start"] * SR):int(e["stop"] * SR)]
        if m["extra"] == "blower": sp, vol = .35 + 1.25 * rpm, allv * (.05 + .17 * load) * (.4 + .6 * rpm)
        else:
            q, sl = 0, []
            for r_, l_ in zip(D[:, 0], D[:, 1]): w = l_ * (.2 + .8 * r_); q += (w - q) * min(1, dt * (2 if w > q else 1.3)); sl.append(q)
            q = np.interp(tt, np.arange(len(D)), sl); sp, vol = .45 + .85 * q, allv * .13 * q ** 2 * (.25 + .75 * load)
        ph = np.cumsum(sp) % len(z); j = ph.astype(int); y += z[j] * vol
    k = int(.25 * SR); y[:k] *= np.linspace(0, 1, k); y[-k:] *= np.linspace(1, 0, k); return y, D
if __name__ == "__main__":
    order = ["Pocket", "Kitsune", "Regent", "Takt", "Raiju", "Vandal", "Tangent", "Falce", "Widowmaker", "Notturna", "Hauler", "Hush"]; parts = []; at = 0; marks = []
    for c in order:
        y, D = play(c); sh = [f"{i/FPS:.1f}s" for i in range(1, len(D)) if D[i, 4] > D[i-1, 4]]; print(f"{c:10s} {MOTOR[c]['engine']:9s} top {D[:,3].max():.0f} mph, shifts at {' '.join(sh)}, peak {abs(y).max():.2f}"); marks.append((at, c)); parts += [y, np.zeros(int(.35 * SR))]; at += len(y) / SR + .35
    y = np.concatenate(parts); y = np.tanh(y * 1.9); W.write("preview.wav", SR, (np.clip(y, -1, 1) * 32767).astype(np.int16)); subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", "preview.wav", "-b:a", "192k", "/mnt/user-data/outputs/Engine_Sounds_Preview.mp3"], check=True)
    print(" | ".join(f"{int(a//60)}:{int(a%60):02d} {c}" for a, c in marks))
