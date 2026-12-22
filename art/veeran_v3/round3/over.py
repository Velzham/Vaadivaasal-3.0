import numpy as np
from PIL import Image,ImageDraw
b=np.load('body.npz');P=b['P'];F=b['F'];ez=float(b['eyez']); ns={}
src=open('jaw.py').read().split('mid=')[0]; exec(src,{'np':np},ns); SIDE,JAW=ns['SIDE'],ns['JAW']
import sys
h=(np.abs(P[:,0])<.12)&(P[:,2]>ez-.19); B_=np.load('base.npz')['isbody']; sy=P[np.cumsum(B_)[np.load('mid.npy')[1]]-1,1]
def pic(kind):
    O=Image.open('../new/ref/%s.png'%kind).convert('RGB'); k=1.386; s=5
    ox,oy=((390+812/4),(70+420/4)) if kind=='side' else (414+494/5,170+115/5)
    box=(int(ox-(95 if kind=='side' else 75)),int(oy-25),int(ox+(30 if kind=='side' else 75)),int(oy+115)); im=O.crop(box).resize(((box[2]-box[0])*s,(box[3]-box[1])*s),3); 
    to=lambda a,z:(((a/k)+ox-box[0])*s,((-z/k)+oy-box[1])*s)
    lay=Image.new('L',im.size,0); d=ImageDraw.Draw(lay)
    for f in F:
        f=f[f>=0]
        if not h[f].all(): continue
        q=P[f]
        if kind=='front' and (q[:,1].min()>-.052 or abs(q[:,0]).max()>.0815 ): continue
        d.polygon([to(-(p[1]-sy)*1000 if kind=='side' else -p[0]*1000,(p[2]-ez)*1000) for p in q],fill=255)
    a=np.asarray(lay)>0; e=a^(np.roll(a,3,0)&np.roll(a,-3,0)&np.roll(a,3,1)&np.roll(a,-3,1)&a); e&=a; r=np.asarray(im).copy(); r[e]=[0,255,255]; return Image.fromarray(r)
A=[pic('side'),pic('front')]; W=Image.new('RGB',(A[0].width+A[1].width+8,A[0].height)); W.paste(A[0],(0,0));W.paste(A[1],(A[0].width+8,0)); W.save('overlay.png'); W.save('../shots/r.png')
