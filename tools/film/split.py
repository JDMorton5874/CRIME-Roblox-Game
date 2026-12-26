#!/usr/bin/env python3
"""split.py <recording id> <shot names...>: finds the magenta marks, turns the picture upright, writes raw/<name>.mp4 and a contact sheet"""
import sys,subprocess,glob,cv2,numpy as np
rid,names=sys.argv[1],sys.argv[2:]
src=glob.glob(f"/mnt/user-data/uploads/tmp-capture-storage/mcp/*/{rid}.mp4")[0]
c=cv2.VideoCapture(src);fps=c.get(5);flags=[]
while True:
    ok,f=c.read()
    if not ok:break
    m=f[::20,::20].reshape(-1,3).astype(int).mean(0);flags.append(m[0]>200 and m[2]>200 and m[1]<60)
segs=[];st=None;seen=False
for i,x in enumerate(flags+[True]):
    if x:
        if st is not None and i-st>10:segs.append((st+2,i-1))
        st=None;seen=True
    elif seen and st is None:st=i
print(fps,len(flags),segs)
cells=[]
for n,(a,b) in zip(names,segs):
    subprocess.run(["ffmpeg","-v","error","-y","-i",src,"-vf",f"trim=start_frame={a}:end_frame={b},setpts=PTS-STARTPTS,transpose=2","-an","-c:v","libx264","-crf","12","-preset","veryfast",f"raw/{n}.mp4"],check=True)
    v=cv2.VideoCapture(f"raw/{n}.mp4");N=int(v.get(7));row=[]
    for q in (0.03,0.35,0.65,0.95):
        v.set(1,int(N*q));ok,f=v.read()
        h,w=f.shape[:2];ch=int(w*16/9);f=f[(h-ch)//2:(h-ch)//2+ch];row.append(cv2.resize(f,(300,533),interpolation=cv2.INTER_AREA))
    cv2.putText(row[0],n,(8,30),0,1,(255,255,255),2);cells.append(np.hstack(row));print(n,N/fps)
if cells:
    cv2.imwrite(f"sheet_{names[0]}.jpg",np.vstack(cells))
