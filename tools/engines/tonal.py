import json, numpy as np, scipy.io.wavfile as W, scipy.signal as S, sys
SR=44100
def per(x, rpm):
    """how much of each band repeats from one engine cycle to the next: 1 all of it, 0 only noise"""
    T=120/rpm*SR; r=[]
    for lo,hi in ((50,200),(200,600),(600,1500),(1500,4000),(4000,9000)):
        s=S.butter(3,[lo/(SR/2),hi/(SR/2)],"band",output="sos"); y=S.sosfilt(s,np.concatenate([x,x]))[len(x):]; k=int(T); f=T-k; z=np.concatenate([y,y]); d=z[k:k+len(y)]*(1-f)+z[k+1:k+1+len(y)]*f; r.append(float((y*d).sum()/np.sqrt((y**2).sum()*(d**2).sum())))
    return " ".join(f"{v:.2f}" for v in r)
if __name__=="__main__":
    b=json.load(open("pack/engines.json"))
    for n in sys.argv[1].split(","):
        x=W.read(f"pack/{n}.wav")[1]/32768
        for l in b[n]["loops"]: print(f"{n:9s} {l['tag']:8s}", per(x[int(l['start']*SR):int(l['stop']*SR)], l["rpm"]))
