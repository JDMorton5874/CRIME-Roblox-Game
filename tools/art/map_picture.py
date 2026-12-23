"""Draws the county map from a scan of the finished map (ground kinds, heights, road lines). Paths are the ones of the machine it ran on."""
import json, glob, re, numpy as np, cv2
D = "raw/"  # the scan of the map, printed by Studio in pieces: ground letters, heights, roads
ids="toolu_01U2WosiUUSd5Po3Mp2ZtCna toolu_01QgYdk6gLMi7VEK9rG3HZuo toolu_01SgWkRNwcTh4VGpfGgvGFLG toolu_01LwZRwcJtwnqjj59Lhd2c6F toolu_01QUc5KcoE78zh77gifnTzeZ toolu_01CcJ3VDeZyGnyLo8km4PYYZ toolu_01GeVoHnCjtMUZoSPdxn1CMU".split()
t="".join(json.load(open(glob.glob(D+i+"-*.json")[0]))[0]["text"] for i in ids)+open(D+"mcp-remote-devices-Roblox_Studio__execute_luau-crwuurbsiyea-fb0bceb6.txt").read()
rows,hts,roads=[p.strip("\n") for p in t.split("\n@\n")[:3]]
rows=rows.split("\n"); W=3067; H=len(rows); print(H)
G=np.zeros((H,W),np.uint8)
for y,r in enumerate(rows):
    x=0
    for k,n in re.findall(r"([a-z?])(\d*)",r):
        n=int(n or 1); G[y,x:x+n]=ord(k); x+=n
    assert x==W,(y,x)
X0,Z0,ST=-1560,-1560,1.5
pal={"w":(58,124,176),"g":(116,164,92),"s":(222,196,148),"r":(200,146,108),"k":(134,146,124),"n":(236,242,248),"d":(150,152,104),"l":(238,234,224),"a":(98,104,114),"c":(176,180,186),"f":(168,172,180),"b":(94,104,122),"?":(255,0,255)}
im=np.zeros((H,W,3),np.uint8)
for k,c in pal.items(): im[G==ord(k)]=c
# tidy the speckle on natural ground, keep the town sharp
nat=np.isin(G,[ord(c) for c in "wgsrkndl"])
soft=im
for q in (9,11,13,15): soft=cv2.medianBlur(soft,q)
im=np.where(nat[...,None],soft,im)
# hills: light from the north-west
h=np.array([[float(v) for v in r.split(",")] for r in hts.split("\n")],np.float32)
h=cv2.resize(cv2.GaussianBlur(h,(0,0),1.7),(W,H),interpolation=cv2.INTER_CUBIC)
gx=cv2.Sobel(h,cv2.CV_32F,1,0,ksize=5)/128/ST*8; gz=cv2.Sobel(h,cv2.CV_32F,0,1,ksize=5)/128/ST*8
shade=np.clip(1+(-gx-gz)*.17,.8,1.14)
shade=np.where(nat&(G!=ord("w")),shade,1); shade=cv2.GaussianBlur(shade.astype(np.float32),(0,0),3)
f=im.astype(np.float32)*shade[...,None]
# shore: lighter water next to land
land=(G!=ord("w")).astype(np.uint8); d=cv2.distanceTransform(1-land,cv2.DIST_L2,5)
f+= (np.exp(-d/16)*(land==0))[...,None]*np.array([34,40,30],np.float32)
# buildings: a dark edge and a small shadow
b=(G==ord("b")).astype(np.uint8); sh=cv2.warpAffine(b,np.float32([[1,0,5],[0,1,6]]),(W,H)); f[(sh==1)&(b==0)]*=.8
e=b-cv2.erode(b,np.ones((3,3),np.uint8)); f[e==1]=(62,70,86)
im=np.clip(f,0,255).astype(np.uint8)
# roads as clean lines, wide ones on top
R=[]
for l in roads.split("\n"):
    k,w,p=l.split("|"); R.append((k,float(w),np.array([[float(a) for a in q.split()] for q in p.split(",")])))
S=8
def px(p): return np.round(((p-[X0,Z0])/ST)*(1<<S)).astype(np.int32)
col={"street":(236,238,242),"avenue":(246,247,250),"highway":(255,196,72),"mountain":(236,232,222),"desert":(240,226,196),"runway":(206,210,218)}
order=["desert","mountain","street","runway","avenue","highway"]
for off,dark in ((7,True),(0,False)):
    for k in order:
        for kk,w,p in R:
            if kk==k: cv2.polylines(im,[px(p)],False,(78,84,98) if dark else col[k],int(round((w*.92+off)/ST)),cv2.LINE_AA,S)
for kk,w,p in R:
    if kk=="highway": cv2.polylines(im,[px(p)],False,(226,150,34),2,cv2.LINE_AA,S)
    if kk=="runway":
        for i in range(0,len(p)-1,3): cv2.line(im,tuple(px(p[i])),tuple(px(p[i+1])),(255,255,255),3,cv2.LINE_AA,S)
cv2.imwrite("/home/claude/work/map_full.png",cv2.cvtColor(im,cv2.COLOR_RGB2BGR))
cv2.imwrite("/home/claude/work/map_small.png",cv2.cvtColor(cv2.resize(im,(1533,1013),interpolation=cv2.INTER_AREA),cv2.COLOR_RGB2BGR))

# six pictures of 1024, each 1533.33 by 1520 studs
import os
os.makedirs("/mnt/user-data/outputs/crime-map",exist_ok=True)
full=cv2.resize(im,(3072,2048),interpolation=cv2.INTER_AREA if False else cv2.INTER_CUBIC)
for r in range(2):
    for c in range(3): cv2.imwrite(f"/mnt/user-data/outputs/crime-map/map_{r+1}{c+1}.png",cv2.cvtColor(full[r*1024:(r+1)*1024,c*1024:(c+1)*1024],cv2.COLOR_RGB2BGR))
