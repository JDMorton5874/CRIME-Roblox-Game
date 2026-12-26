#!/usr/bin/env python3
"""edit.py out.mp4 | edit.py --sheet out.jpg | edit.py --at 1.2,3.4 out.jpg
The cut is written in beats, so the same edit fits any version of the song: only SONG, START and BPM change."""
import cv2,numpy as np,math,subprocess,sys
from PIL import Image,ImageDraw,ImageFont
W,H,FPS=1080,1920,30
SONG="song.wav";BPM=84.0;START=0.0+3*4*60/BPM;BEATS=40
BEAT=60/BPM;N=round(BEATS*BEAT*FPS)
# name, first beat, clip second at the cut, height in the picture (0 top 1 bottom), zoom from, zoom to, how it comes in
CUT=[
 ("s1",  0, 0.10, .50, 1.00, 1.05, "cut"),
 ("s15", 4, 1.27, .50, 1.00, 1.03, "drop"),
 ("s16", 6, 0.30, .50, 1.04, 1.00, "whip"),
 ("s3",  8, 0.35, .50, 1.00, 1.05, "whip"),
 ("s12",12, 0.90, .52, 1.00, 1.04, "whip"),
 ("a2", 14, 0.60, .50, 1.00, 1.05, "cut"),
 ("s13w",16, 0.40, .52, 1.00, 1.05, "flash"),
 ("s4", 20, 0.60, .52, 1.00, 1.04, "whip"),
 ("s5", 24, 0.55, .52, 1.00, 1.06, "flash"),
 ("s10",28, 0.05, .50, 1.00, 1.03, "cut"),
 ("s6", 32, 1.05, .46, 1.00, 1.04, "fade"),
 ("s7", 34, 1.35, .54, 1.00, 1.05, "cut"),
 ("s8", 36, 0.10, .47, 1.00, 1.05, "fade"),
]
FD="/usr/share/fonts/truetype/google-fonts/"
def font(kind,size):
    import glob
    p={"serif":["fonts/InstrumentSerif-Italic.ttf"],
       "sans":[FD+"Poppins-Bold.ttf"]}[kind][0]
    f=ImageFont.truetype(p,size)
    return f
# words: text, kind, size, y, first beat, last beat, first word already there on frame 1
WORDS=[
 ("she only shows up","serif",124,300,0,3.9,True),
 ("at night","serif",124,410,2,3.9,False),
 ("filmed in my own","sans",46,330,8,11.9,False),
 ("roblox game","sans",46,394,8.5,11.9,False),
 ("so i keep driving","serif",128,320,12,13.95,False),
 ("ghost girl","serif",190,300,24,27.9,False),
 ("of my dreams","serif",132,498,25,27.9,False),
 ("THE KID HOPE","sans",42,676,26,27.9,False),
 ("every time i get close","serif",118,300,32,37.5,False),
 ("she's gone","serif",176,290,38,40,False),
]
GAMMA={"s3":.74,"a2":1.12,"s7":1.12,"s8":1.05,"s6":1.05}
clips={}
def frames(name):
    if name not in clips:
        c=cv2.VideoCapture(f"raw/{name}.mp4");fps=c.get(5);l=[]
        while True:
            ok,f=c.read()
            if not ok:break
            l.append(f)
        clips[name]=(fps,l)
    return clips[name]
def shot(i,t):
    """the picture of cut i at time t of the video, full size"""
    name,b0,at,cy,z0,z1,_=CUT[i];end=CUT[i+1][1] if i+1<len(CUT) else BEATS
    dt=t-b0*BEAT;fps,l=frames(name);k=min(max(at+dt,0)*fps,len(l)-1.001)
    f=l[int(k+.5)]
    p=np.clip(dt/((end-b0)*BEAT),0,1);beat=t/BEAT
    # a soft push on the first beat of every bar once the drums are in, never a shake
    since=(beat%4)*BEAT;push=.022*math.exp(-since/.16) if beat>=4 and beat<36 else 0
    z=z0+(z1-z0)*p+push
    h,w=f.shape[:2];s=W/w*z;cx,cyy=w/2,h/2+(cy-.5)*h
    M=np.float32([[s,0,W/2-cx*s],[0,s,H/2-cyy*s]])
    o=cv2.warpAffine(f,M,(W,H),flags=cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
    if name in GAMMA:o=cv2.LUT(o,np.uint8(np.power(np.arange(256)/255.,GAMMA[name])*255+.5))
    b=cv2.GaussianBlur(o,(0,0),1.6);return cv2.addWeighted(o,1.55,b,-.55,0)
def whip(img,amt):
    k=max(3,int(amt)|1);return cv2.blur(img,(k,1))
# ---- look: blue shadows, warm lights, a little more contrast
x=np.arange(256)/255.
def curve(lift,gain,g):return np.clip((lift+(1-lift)*np.power(x,g)*gain)*255,0,255)
LUT=np.zeros((1,256,3),np.uint8);LUT[0,:,0]=curve(.030,.985,.90);LUT[0,:,1]=curve(.012,.965,.96);LUT[0,:,2]=curve(.018,.985,.93)
yy,xx=np.mgrid[0:H,0:W].astype(np.float32);d=np.sqrt(((xx-W/2)/(W*.75))**2+((yy-H/2)/(H*.68))**2)
VIG=cv2.merge([np.uint8(255*np.clip(1.06-.42*np.clip(d-.35,0,1)**1.4,0,1))]*3)
rng=np.random.default_rng(3);GR=[cv2.resize(rng.normal(0,2.2,(H//2,W//2)).astype(np.float32),(W,H),interpolation=cv2.INTER_LINEAR) for _ in range(6)]
GP=[cv2.merge([np.uint8(np.clip(g,0,255))]*3) for g in GR];GM=[cv2.merge([np.uint8(np.clip(-g,0,255))]*3) for g in GR]
def look(img,n):
    img=cv2.LUT(img,LUT)
    q=cv2.resize(img,(W//4,H//4),interpolation=cv2.INTER_AREA);_,hi=cv2.threshold(q,165,255,cv2.THRESH_TOZERO)
    glow=cv2.resize(cv2.GaussianBlur(hi,(0,0),9),(W,H),interpolation=cv2.INTER_LINEAR);img=cv2.addWeighted(img,1,glow,.17,0)
    img=cv2.multiply(img,VIG,scale=1/255.)
    return cv2.subtract(cv2.add(img,GP[n%6]),GM[n%6])
# ---- words
def sprites():
    out=[]
    for text,kind,size,y,b0,b1,first in WORDS:
        f=font(kind,size);sp=f.getlength(" ")*(1.0 if kind=="serif" else 1.2);ws=text.split();wd=[f.getlength(w) for w in ws];tot=sum(wd)+sp*(len(ws)-1);x0=(W-tot)/2;pad=60;step=.5 if len(ws)>1 else 0;l=[]
        for j,w in enumerate(ws):
            im=Image.new("L",(int(wd[j])+2*pad,int(size*1.5)+2*pad),0);ImageDraw.Draw(im).text((pad,pad),w,font=f,fill=255)
            a=np.asarray(im).astype(np.float32)/255;g=cv2.GaussianBlur(a,(0,0),16);s=cv2.GaussianBlur(a,(0,0),7)
            l.append((a,g,s,int(x0-pad),int(y-pad),0 if first else b0+j*step*(.5 if len(ws)>3 else 1)))
            x0+=wd[j]+sp
        out.append((l,b1,first))
    return out
SP=None
def words(img,t):
    global SP
    SP=SP or sprites();beat=t/BEAT
    for l,b1,first in SP:
        for a,g,s,x0,y0,b in l:
            if beat<b-1e-6 or beat>=b1:continue
            since=(beat-b)*BEAT;k=1 if first and beat<1.2 else min(1,since/.16);k=k*k*(3-2*k);out=min(1,(b1-beat)*BEAT/.14);al=k*out
            dy=int((1-k)*26);h,w=a.shape;X0,Y0=max(x0,0),max(y0+dy,0);X1,Y1=min(x0+w,W),min(y0+dy+h,H)
            sx,sy=X0-x0,Y0-(y0+dy);r=img[Y0:Y1,X0:X1].astype(np.float32);cut=(slice(sy,sy+Y1-Y0),slice(sx,sx+X1-X0))
            r*=1-(.72*al*np.clip(s[cut]*1.5,0,1))[...,None];r+=(g[cut]*al*95)[...,None]*np.float32([1,.72,.55]);m=(a[cut]*al)[...,None];r=r*(1-m)+m*np.float32([255,252,246])
            img[Y0:Y1,X0:X1]=np.clip(r,0,255).astype(np.uint8)
    return img
def picture(n):
    t=n/FPS;beat=t/BEAT;i=max(j for j,c in enumerate(CUT) if c[1]<=beat+1e-6)
    img=shot(i,t);how=CUT[i][6];dt=t-CUT[i][1]*BEAT
    nx=CUT[i+1] if i+1<len(CUT) else None;left=(nx[1]*BEAT-t) if nx else 9
    if how=="whip" and dt<.1:img=whip(img,150*(1-dt/.1))
    if nx and nx[6]=="whip" and left<.1:img=whip(img,150*(1-left/.1))
    if nx and nx[6]=="fade" and left<.17:img=cv2.addWeighted(img,.5+left/.34,shot(i+1,t),.5-left/.34,0)
    if how=="fade" and dt<.17:img=cv2.addWeighted(img,.5+dt/.34,shot(i-1,t),.5-dt/.34,0)
    img=look(img,n)
    if how in("flash","drop") and dt<.3:
        a=(.85 if how=="drop" else .5)*math.exp(-dt/.075);img=cv2.addWeighted(img,1-a,np.full_like(img,(255,240,225)),a,0)
    return words(img,t)
def main():
    a=sys.argv[1:]
    if a[0] in("--sheet","--at"):
        ts=[float(v) for v in a[1].split(",")] if a[0]=="--at" else [(c[1]+q)*BEAT for c in CUT for q in(.02,1.0,1.9)]
        out=a[-1];im=[cv2.resize(picture(int(round(t*FPS))),(270,480),interpolation=cv2.INTER_AREA) for t in ts]
        for t,m in zip(ts,im):cv2.putText(m,f"{t:.2f}",(6,20),0,.55,(90,255,255),1)
        c=6 if a[0]=="--at" else 9
        while len(im)%c:im.append(im[0]*0)
        cv2.imwrite(out,np.vstack([np.hstack(im[k:k+c]) for k in range(0,len(im),c)]));return
    out=a[0]
    p=subprocess.Popen(["ffmpeg","-v","error","-y","-f","rawvideo","-pix_fmt","rgb24","-s",f"{W}x{H}","-r",str(FPS),"-i","-","-ss",f"{START:.5f}","-t",f"{N/FPS:.5f}","-i",SONG,"-af",f"afade=t=in:d=0.01,afade=t=out:st={N/FPS-.03:.4f}:d=0.03","-c:v","libx264","-preset","slow","-crf","21","-pix_fmt","yuv420p","-colorspace","bt709","-color_primaries","bt709","-color_trc","bt709","-c:a","aac","-b:a","256k","-movflags","+faststart",out],stdin=subprocess.PIPE)
    for n in range(N):p.stdin.write(cv2.cvtColor(picture(n),cv2.COLOR_BGR2RGB).tobytes())
    p.stdin.close();assert p.wait()==0,"ffmpeg failed"
    print(out,N,"frames",N/FPS,"s")
main()
