from PIL import Image,ImageFilter
import numpy as np
from collections import deque
def pieces(A):
    lab=np.zeros(A.shape,int);n=[0]
    for i,j in zip(*np.where(A)):
        if lab[i,j]:continue
        k=len(n);q=deque([(i,j)]);lab[i,j]=k;c=0
        while q:
            p,o=q.popleft();c+=1
            for u,v in((p+1,o),(p-1,o),(p,o+1),(p,o-1)):
                if 0<=u<A.shape[0] and 0<=v<A.shape[1] and A[u,v] and not lab[u,v]:lab[u,v]=k;q.append((u,v))
        n.append(c)
    return lab,n
# boxes where only scarf can be: x0,y0,x1,y1
Z={'back':(553,150,760,330),'front':(395,150,442,262),'side':(395,150,428,262),'q':(395,150,436,262)}
for n,(x0,y0,x1,y1) in Z.items():
    a=np.array(Image.open(f'ref/{n}_body.png'));H,W=a.shape[:2];y,x=np.mgrid[:H,:W];r,g,b=[a[...,i].astype(int) for i in range(3)]
    z=(x>x0)&(x<x1)&(y>y0)&(y<y1); red=(r>45)&(g<(.27 if n=='back' and 1 else .42)*r)&(b<.45*r)
    m=np.array(Image.fromarray(((z&red)*255).astype('uint8')).filter(ImageFilter.MaxFilter(5)))>0
    if n=='back': m|=(x>556)&(y>250)&(y<262+(x-556)*.52)
    a[m&z]=0; a[a[...,3]<100]=0
    lab,c=pieces(a[...,3]>0); a[lab!=int(np.argmax(c))]=0
    lab,c=pieces(a[...,3]>0); print(n,'pieces',len(c)-1,'pixels',max(c),'removed',int((m&z).sum()))
    Image.fromarray(a).save(f'ref/{n}_up.png')
