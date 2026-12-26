import cv2,numpy as np,librosa,sys,subprocess
f=sys.argv[1];want=[float(b) for b in sys.argv[2].split(",")];bpm=float(sys.argv[3])
c=cv2.VideoCapture(f);fps=c.get(5);p=None;d=[]
while True:
    ok,x=c.read()
    if not ok:break
    x=cv2.resize(x,(54,96),interpolation=cv2.INTER_AREA).astype(np.float32)
    d.append(0 if p is None else np.abs(x-p).mean());p=x
d=np.array(d);subprocess.run(["ffmpeg","-v","error","-y","-i",f,"-ac","1","-ar","22050","/tmp/s.wav"],check=True)
y,sr=librosa.load("/tmp/s.wav",sr=22050);o=librosa.onset.onset_strength(y=y,sr=sr,hop_length=64);t=librosa.times_like(o,sr=sr,hop_length=64);per=60/bpm
sc=[(o[np.clip(((np.arange(q,t[-1],per))*sr/64).round().astype(int),0,len(o)-1)].mean(),q) for q in np.arange(-.08,.08,.004)+per]
off=max(sc)[1]-per;print(f"beats in the finished file sit {off*1000:+.0f} ms from the grid")
for b in want:
    T=b*per;a=int(max(1,(T-.12)*fps));z=int((T+.12)*fps)+1;k=a+int(np.argmax(d[a:z]));print(f"beat {b:4.0f} at {T:6.3f}s, picture changes at {k/fps:6.3f}s, {1000*(k/fps-T):+.0f} ms")
