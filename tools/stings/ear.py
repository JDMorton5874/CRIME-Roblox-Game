"""An ear that has heard two million clips: says what a sound is. python3 ear.py file.wav ..."""
import sherpa_onnx, soundfile as sf, soxr, sys, glob, numpy as np
D = "/home/claude/ear/sherpa-onnx-ced-small-audio-tagging-2024-04-19/"
tag = sherpa_onnx.AudioTagging(sherpa_onnx.AudioTaggingConfig(model=sherpa_onnx.AudioTaggingModelConfig(ced=glob.glob(D + "model.int8.onnx")[0], num_threads=2, provider="cpu"), labels=D + "class_labels_indices.csv", top_k=9))
def hear(x, sr):
    m = x.mean(1) if x.ndim > 1 else x; m = soxr.resample(m.astype(np.float32), sr, 16000); m = np.pad(m, (0, max(0, 16000 * 2 - len(m)))); s = tag.create_stream(); s.accept_waveform(16000, m); return [(e.name, e.prob) for e in tag.compute(s)]
if __name__ == "__main__":
    for f in sys.argv[1:]: x, sr = sf.read(f, always_2d=True); print(f"{f.split('/')[-1]:22s}", ", ".join(f"{n} {p:.2f}" for n, p in hear(x, sr)))
