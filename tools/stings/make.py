"""out/*.wav -> what the game loads (ogg), one sheet with all short sounds, and a preview"""
import soundfile as sf, numpy as np, os, json, subprocess
SR = 44100; O = "/mnt/user-data/outputs/crime-sounds/"
BIG = "passed delivered levelup medal yours escaped failed busted oof wanted title alarm".split(); SMALL = "cash ching good wrong objective checkpoint count go dap note plate message click".split()
rd = lambda n: sf.read(f"out/{n}.wav", dtype="float32", always_2d=True)[0]
def ogg(name, x): sf.write(f"/tmp/{name}.wav", x, SR); subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"/tmp/{name}.wav", "-c:a", "libvorbis", "-q:a", "7", O + name + ".ogg"], check=True)
for n in BIG: ogg("cc_" + n, rd(n))
t = .25; parts = []; at = {}
for n in SMALL:
    x = rd(n); at[n] = [round(t, 3), round(t + len(x) / SR, 3)]; k = int(np.ceil((len(x) / SR + .45) * 10) / 10 * SR); parts.append(np.pad(x, ((0, k - len(x)), (0, 0)))); t += k / SR
ogg("cc_small", np.concatenate([np.zeros((int(.25 * SR), 2), np.float32)] + parts)); json.dump(at, open("out/small.json", "w")); print(at)
seq = []; t = 0; marks = []
for n in "passed delivered levelup medal yours escaped failed busted oof wanted title".split() + "count count count go checkpoint dap objective good wrong cash message".split():
    x = rd(n); gap = .75 if n in BIG else .55
    if n == "count": x = x[:SR]; gap = 0
    marks.append((n, t)); seq += [x, np.zeros((int(gap * SR), 2), np.float32)]; t += len(x) / SR + gap
sf.write("/tmp/p.wav", np.concatenate(seq), SR); subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "/tmp/p.wav", "-b:a", "256k", O + "New_Win_and_Lose_Sounds.mp3"], check=True)
print(" ".join(f"{n} {int(q // 60)}:{int(q % 60):02d}" for n, q in marks), f"end {t:.0f}s")
