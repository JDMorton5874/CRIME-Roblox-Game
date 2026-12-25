import numpy as np, soundfile as sf
N = "C C# D Eb E F F# G Ab A Bb B".split()
want = dict(passed=((2.9, 3.9), "E Ab B D G"), delivered=((1.35, 1.9), "E Ab B D F#"), levelup=((1.4, 2.0), "E Ab B C# F#"), medal=((.65, 1.2), "E Ab B D F#"), yours=((1.3, 2.2), "E Ab B F#"), escaped=((1.9, 2.8), "A G C# F# B"), failed=((2.1, 3.2), "E Bb D G"), busted=((.8, 1.6), "Bb F D"), oof=((.5, 1.9), "E B G Bb"), wanted=((.05, .5), "E Bb"), title=((.3, 1.), "E B G D F#"))
for k, ((a, b), notes) in want.items():
    x, sr = sf.read(f"out/{k}.wav"); y = x[int(a * sr):int(b * sr)].mean(1); n = 1 << 18; X = np.abs(np.fft.rfft(y * np.hanning(len(y)), n)); f = np.fft.rfftfreq(n, 1 / sr); c = np.zeros(12); off = []
    lo, hi = int(75 * n / sr), int(1300 * n / sr); top = X[lo:hi].max()
    for i in range(lo, hi):
        if X[i] > .07 * top and X[i] == X[max(0, i - 25):i + 26].max(): m = 69 + 12 * np.log2(f[i] / 440); r = round(m); c[r % 12] += X[i]; off.append(((m - r) * 100, X[i]))
    o = np.array(off); c /= c.sum(); good = {N.index(q) for q in notes.split()}; bad = sorted(((c[i], N[i]) for i in range(12) if i not in good and c[i] > .02), reverse=True)
    print(f"{k:10s} right notes {sum(c[i] for i in good) * 100:3.0f}%  strongest {' '.join(N[i] for i in np.argsort(-c)[:5]):16s} stray {', '.join(f'{b} {a * 100:.0f}%' for a, b in bad) or '-':22s} tuning avg {np.average(o[:, 0], weights=o[:, 1]):+.0f} cents, spread {np.sqrt(np.average((o[:, 0]) ** 2, weights=o[:, 1])):.0f}")
