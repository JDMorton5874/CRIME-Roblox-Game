import numpy as np, scipy.io.wavfile as W
from synth import SR, shape, judge
# an electric motor: a few clean tones that sit close together, and a little air
n = int(3.2 * SR); t = np.arange(n) / SR; rng = np.random.default_rng(21); x = np.zeros(n)
f = lambda hz: round(hz * 3.2) / 3.2
for hz, a in ((150, .5), (300, 1), (301.2, .5), (450, .32), (600, .42), (601.9, .2), (900, .16), (1200, .1), (1803, .05), (2400, .03)):
    x += a * np.sin(2 * np.pi * f(hz) * t + rng.uniform(0, 6.28))
nz = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, n)) * shape(n, [(20, -60), (200, -20), (500, 0), (1500, -4), (4000, -20), (20000, -60)]), n)
x = x / x.std() + nz / nz.std() * .22; x *= .16 / x.std()
W.write("out/volt.wav", SR, (x * 32767).astype(np.int16)); print(judge(x))
