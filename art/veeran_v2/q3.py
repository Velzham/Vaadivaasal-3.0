from PIL import Image,ImageDraw,ImageFilter
import numpy as np
O=np.array(Image.open('ref/q.png').convert('RGB')).astype(float);A=np.array(Image.open('ref/q_up.png').convert('RGBA'));H,W=A.shape[:2];y,x=np.mgrid[:H,:W]
pt=lambda L:[(p[0]/5+380,p[1]/5+80) for p in L]            # traced on a 5x view, origin (380,80)
def poly(L,b=.6):
    m=Image.new('L',(W*4,H*4));ImageDraw.Draw(m).polygon([(a*4,c*4) for a,c in pt(L)],fill=255);return np.asarray(m.resize((W,H),3).filter(ImageFilter.GaussianBlur(b)))/255.
hair=poly([(420,-420),(200,-420),(20,-300),(-90,-100),(-40,120),(20,300),(60,430),(170,490),(225,510),(250,470),(270,300),(420,200)],0)
nape=poly([(300,640),(270,740),(255,830),(320,900),(385,890),(400,850),(395,640)],0)
solid=poly([(400,60),(290,320),(245,420),(243,470),(258,500),(272,580),(312,640),(372,672),(425,668),(520,60)],.8)     # headband end, ear
bg=(O[...,0]-O[...,2]>60)&(A[...,3]<10)&(x<430)&(y<330)&(O[...,0]>120)&(O[...,1]>60); X=np.stack([np.ones(bg.sum()),x[bg],y[bg]],1); w=np.linalg.lstsq(X,O[bg],rcond=None)[0]; B=w[0]+x[...,None]*w[1]+y[...,None]*w[2]
lum=O.mean(2);lb=B.mean(2); dark=np.clip((lb-lum-10)/38,0,1)
glow=np.clip((lum-lb-18)/40,0,1)*np.asarray(Image.fromarray(((dark>.8)*255).astype('uint8')).filter(ImageFilter.GaussianBlur(3)))/255.*1.6
red=(O[...,0]>95)&(O[...,0]/(O[...,1]+1)>2.6)
al=np.clip(dark+np.clip(glow,0,1),0,1); m=np.maximum(hair*al,nape*al*(~red)); m=np.maximum(m,solid); m*=(x<=470)
region=(x<470)&(y>0)&(y<262)
old=A[...,3]/255.; keep=np.where(region&((hair>.5)|(nape>.5)|(x<416)),0,old); k2=np.clip((x-440)/60,0,1); top=(y<100)&(x>=440)&(x<500); f=np.maximum(keep,m); f=np.where(top,old*np.clip(k2+al,0,1),f)
A[...,:3]=np.where((m>.02)[...,None],O,A[...,:3]).astype('uint8');A[...,3]=(f*255).astype('uint8')
Image.fromarray(A).save('ref/q_new.png')
