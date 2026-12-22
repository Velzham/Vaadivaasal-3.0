import numpy as np
from PIL import Image,ImageDraw
a=np.array(Image.open('../new/ref/side_up.png').convert('RGBA')); O=np.array(Image.open('../new/ref/side.png').convert('RGB')).astype(int)
rows=np.arange(150,300); ex=np.array([np.where(a[r,:,3]>128)[0].max() if (a[r,:,3]>128).any() else 0 for r in rows])
b=np.load('body.npz');P=b['P'];F=b['F'];ez=float(b['eyez'])
m=abs(P[:,0])<.03; 
def prof(z):
    best=9
    for f in PF:
        for i in range(4):
            p,q=P[f[i]],P[f[(i+1)%4]]
            if (p[2]-z)*(q[2]-z)<=0 and p[2]!=q[2]: best=min(best,p[1]+(q[1]-p[1])*(z-p[2])/(q[2]-p[2]))
    return best
PF=[f for f in F if f[3]>=0 and m[f].all() and P[f,1].min()<-.10 and P[f,2].min()>ez-.14 and P[f,2].max()<ez+.05]

zs=np.linspace(ez-.13,ez+.04,86); y=np.array([prof(z) for z in zs]); print('mine mm',[(round((z-ez)*1000),round(v*1000,1)) for z,v in zip(zs,y)][::3])
np.savez('prof.npz',rows=rows,ex=ex,zs=zs-ez,y=y)
