"""Sirens, made the way a real one makes them: a circuit sweeps a square wave between two pitches, an amplifier drives it hard,
and a horn speaker on the roof lets through what a horn speaker can. Then the street answers with a few echoes.
Every loop goes round without a seam. python3 sirens.py -> out/sirens.ogg and the places of the loops in it"""
import numpy as np, soundfile as sf, json, os, subprocess
from scipy.signal import butter, sosfilt
SR = 44100; rng = np.random.default_rng(18)
def around(f, x):
    """a filter for something that goes round and round: three rounds, and only the last one counts"""
    return f(np.concatenate([x, x, x]))[-len(x):]
def sweep(lo, hi, up, secs, rounds):
    """pitch over time: a capacitor charges (up: its share of the round) and discharges, so both ends are curved"""
    n = int(round(secs * SR)); t = np.arange(n) / n; k = 2.2
    rise = (1 - np.exp(-k * t / up)) / (1 - np.exp(-k)); fall = (np.exp(-k * (t - up) / (1 - up)) - np.exp(-k)) / (1 - np.exp(-k))
    return np.tile(lo * (hi / lo) ** np.where(t < up, rise, fall), rounds)
def horn(f, low=430, top=3900, body=((950, 5, 2.2), (1750, 6, 3.0), (2700, 4, 3.5))):
    ph = np.cumsum(f) / SR; ph *= np.round(ph[-1]) / ph[-1]                       # a whole number of waves, so that the ends meet
    x = np.zeros(len(f))
    for h in range(1, 40, 2): x += np.where(f * h < 15000, np.sin(2 * np.pi * h * ph + .15 * h) / h, 0)      # a square wave without aliasing
    x += .10 * sum(np.where(f * h < 15000, np.sin(2 * np.pi * h * ph) / h, 0) for h in range(2, 30, 2))       # no circuit is perfectly even
    x = np.tanh(1.7 * x)
    def speaker(y):
        y = sosfilt(butter(3, low / (SR / 2), "high", output="sos"), y); y = sosfilt(butter(2, top / (SR / 2), "low", output="sos"), y)
        for fc, g, q in body:
            A = 10 ** (g / 40); w = 2 * np.pi * fc / SR; a = np.sin(w) / (2 * q); b = np.array([1 + a * A, -2 * np.cos(w), 1 - a * A]); c = np.array([1 + a / A, -2 * np.cos(w), 1 - a / A]); y = sosfilt(np.concatenate([b, c])[None] / c[0], y)
        return np.tanh(y * 1.15)
    x = around(speaker, x); x /= np.abs(x).max()
    out = np.stack([x, x], 1)
    for i in range(9):                                                             # house fronts left and right
        d = int(rng.uniform(.035, .34) * SR); g = .34 * np.exp(-d / SR * 6); far = around(lambda y: sosfilt(butter(1, 2600 * np.exp(-d / SR * 2) / (SR / 2), "low", output="sos"), y), np.roll(x, d)); p = rng.uniform(.15, .85); out[:, 0] += far * g * (1 - p) * 1.4; out[:, 1] += far * g * p * 1.4
    return out / np.abs(out).max() * .82
LOOPS = {
    "police": horn(sweep(680, 1560, .42, 4.6, 2)), "policeNear": horn(sweep(690, 1580, .5, .315, 12)),
    "sheriff": horn(sweep(560, 1340, .46, 5.4, 2), body=((820, 5, 2.2), (1500, 6, 3), (2350, 4, 3))), "sheriffNear": horn(sweep(570, 1360, .5, .36, 12), body=((820, 5, 2.2), (1500, 6, 3), (2350, 4, 3))),
    "rescue": horn(sweep(400, 1050, .5, 6.6, 2), low=330, top=3300, body=((640, 5, 2), (1250, 6, 2.6), (2100, 4, 3))), "rescueNear": horn(sweep(430, 1120, .5, .42, 10), low=330, top=3300, body=((640, 5, 2), (1250, 6, 2.6), (2100, 4, 3))),
}
if __name__ == "__main__":
    os.makedirs("out", exist_ok=True); parts = []; at = {}; t = 0; pad = int(.15 * SR)
    for n, x in LOOPS.items():
        k = np.sqrt((x ** 2).mean()); y = np.concatenate([x[-pad:], x, x[:pad]]); at[n] = [round((t + pad) / SR, 4), round((t + pad + len(x)) / SR, 4), round(float(k), 3)]; gap = np.zeros((int(.2 * SR), 2)); parts += [y, gap]; t += len(y) + len(gap); sf.write(f"out/{n}.wav", x, SR)
    sf.write("/tmp/sirens.wav", np.concatenate(parts).astype(np.float32), SR); subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "/tmp/sirens.wav", "-c:a", "libvorbis", "-q:a", "6", "out/sirens.ogg"], check=True); json.dump(at, open("out/sirens.json", "w")); print(at, os.path.getsize("out/sirens.ogg"))
