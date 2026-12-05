import time, math, numpy as np
from PIL import Image
t0=time.time()
import terrain as T
t=T.Terrain(); print("build s", round(time.time()-t0,1))
H=t.H; x,z=T.X,T.Z
nrm=np.stack(np.gradient(H, T.CELL), -1)
ny=1/np.sqrt(1+nrm[...,0]**2+nrm[...,1]**2)
shade=np.clip(0.55+(-nrm[...,1]*0.5+nrm[...,0]*0.4+0.7)*ny*0.6,0.2,1.3)
col=np.zeros(H.shape+(3,)); col[:]=(0.25,0.42,0.15)
hi=np.clip((H-40)/200,0,1)[...,None]; col=col*(1-hi)+np.array([0.55,0.52,0.48])*hi
col[ny<0.72]=(0.45,0.43,0.40)
road=t.ROADD<t.ROADW; col[road]=(0.62,0.46,0.28)
col*=shade[...,None]
water=t.is_water(x,z); col[water]=(0.1,0.3,0.5)
outside=t.r>t.R+14; col[outside]=(0.02,0.03,0.06)
walk=(~water)&(t.r<t.R-10)&(ny>math.cos(math.radians(38)))
xs=x[walk]; zs=z[walk]
print("WALKABLE X %.0f..%.0f = %.0f m ; Z %.0f..%.0f = %.0f m ; area %.2f km2 (%.0f%% of inner disc)"%(xs.min(),xs.max(),xs.max()-xs.min(),zs.min(),zs.max(),zs.max()-zs.min(),walk.sum()*16/1e6, 100*walk.sum()/((t.r<t.R-10).sum())))
a=np.radians(np.arange(180)); d=T.edge_r(a)+T.edge_r(a+np.pi)-20
print("rim-to-rim diameter through centre: min %.0f max %.0f"%(d.min(),d.max()))
for nm,p in [("village",T.V),("cave",T.CAVE),("col",T.COL),("ogre",T.OGRE),("gob",T.GOB),("marsh",T.MARSH),("peak",T.MT)]:
    print(nm, round(float(t.h(*p)),1))
for r in t.roads:
    pr=r['prof']; g=np.abs(np.diff(pr))/4
    print("%-28s len %5.0f m  max grade %3.0f%%  mean %3.0f%%"%(r['name'],len(pr)*4,g.max()*100,g.mean()*100))
for r in t.rivers: print(r['name'], round(r['prof'][0],1), "->", round(r['prof'][-1],1), "len", len(r['prof'])*4)
img=Image.fromarray((np.clip(col,0,1)*255).astype(np.uint8)); img.save("C:/Users/DM/AppData/Local/Temp/claude/s/927120336520/scratchpad/terrain_map.png")
for r in t.roads:
    pr=r['prof']; g=np.abs(np.diff(pr))/4; i=int(g.argmax())
    if g.max()>0.2: print("steep", r['name'], "at", r['samples'][i].round(), "sample", i, "of", len(pr))
