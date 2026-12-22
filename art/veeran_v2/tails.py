from PIL import Image,ImageFilter
import numpy as np
# line under the tails (x0,y0 at the head)->(x1,y1), and direction the tails fly
L={'front':((440,248),(150,445),-1),'side':((428,250),(150,400),-1),'back':((556,262),(880,455),1),'q':((436,238),(137,565),-1)}
for n,((x0,y0),(x1,y1),d) in L.items():
    a=np.array(Image.open(f'ref/{n}_cut.png').convert('RGBA')); H,W=a.shape[:2]; y,x=np.mgrid[:H,:W]; r,g,b=[a[...,i].astype(int) for i in range(3)]
    t=(x-x0)/(x1-x0); under=y0+t*(y1-y0); z=(t>0)&(y<under)
    red=(r>70)&(r-g>.62*r)
    hair=(abs(x-x0)<38)&~red
    a[z&~hair]=0
    im=Image.fromarray(a); A=np.array(im.split()[3])>128
    # keep the largest piece
    from collections import deque
    s=A[::4,::4]; lab=np.zeros(s.shape,int); k=0; best=(0,0)
    for i,j in zip(*np.where(s)):
        if lab[i,j]:continue
        k+=1;q=deque([(i,j)]);lab[i,j]=k;c=0
        while q:
            p,o=q.popleft();c+=1
            for u,v in((p+1,o),(p-1,o),(p,o+1),(p,o-1)):
                if 0<=u<s.shape[0] and 0<=v<s.shape[1] and s[u,v] and not lab[u,v]:lab[u,v]=k;q.append((u,v))
        best=max(best,(c,k))
    keep=np.array(Image.fromarray(((lab==best[1])*255).astype('uint8')).resize((W,H),0).filter(ImageFilter.MaxFilter(9)))>0
    a[~keep]=0; Image.fromarray(a).save(f'ref/{n}_body.png')
