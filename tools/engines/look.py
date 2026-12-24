import numpy as np, sys
SR=44100
def bands(x):
    P=np.abs(np.fft.rfft(x*np.hanning(len(x))))**2; f=np.fft.rfftfreq(len(x),1/SR); k=np.floor(np.log2(np.maximum(f,16)/31.25)+.5); a=P.sum()
    return " ".join(f"{10*np.log10(P[k==i].sum()/a+1e-9):.0f}" for i in range(10))
if __name__=="__main__":
    x=np.fromfile(sys.argv[1],np.float32).reshape(-1,4)
    print("bands 31 62 125 250 500 1k 2k 4k 8k 16k")
    for c,n in enumerate(("exhaust L","exhaust R","intake","block")): 
        y=x[:,c]-x[:,c].mean(); print(f"{n:10s}",bands(y),"crest %.1f"%(abs(y).max()/y.std()))
    y=x[:,0]+x[:,1]; y=y-y.mean(); print("both      ",bands(y),"crest %.1f"%(abs(y).max()/y.std()))
