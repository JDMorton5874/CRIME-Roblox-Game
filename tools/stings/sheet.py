import numpy as np, soundfile as sf, matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt, sys, warnings; warnings.filterwarnings("ignore")
names = sys.argv[1].split(","); fig, ax = plt.subplots(len(names), 2, figsize=(15, 1.35 * len(names)), width_ratios=(1, 1.4))
for i, n in enumerate(names):
    x, sr = sf.read(f"out/{n}.wav"); t = np.arange(len(x)) / sr; a, b = ax[i]
    a.fill_between(t[::60], [x[j:j + 60].max() for j in range(0, len(x), 60)][: len(t[::60])], [x[j:j + 60].min() for j in range(0, len(x), 60)][: len(t[::60])], lw=0); a.set_ylim(-1, 1); a.set_xlim(0, 6.6); a.set_ylabel(n, rotation=0, ha="right", fontsize=11); a.set_yticks([])
    b.specgram(x.mean(1), NFFT=2048, Fs=sr, noverlap=1536, cmap="magma", vmin=-125, vmax=-35); b.set_yscale("symlog", linthresh=400); b.set_ylim(30, 16000); b.set_xlim(0, 6.6); b.set_yticks([])
fig.tight_layout(h_pad=.1); fig.savefig("out/sheet.png", dpi=62)
