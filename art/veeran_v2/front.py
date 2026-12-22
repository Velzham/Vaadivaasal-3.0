from PIL import Image,ImageFilter
import numpy as np
a=np.array(Image.open('ref/front_cut.png').convert('RGBA'));H,W=a.shape[:2];y,x=np.mgrid[:H,:W]
# right edge of the scarf, traced on a 3x view of the original: (x,y) in that view
T=[(372,300),(372,404),(438,408),(452,428),(456,445),(453,470),(454,500),(461,540),(476,574),(492,601),(494,622),(503,645),(518,664),(543,690),(552,720),(549,752),(530,775)]
px=[p[0]/3+279 for p in T];py=[p[1]/3+19 for p in T]
edge=np.interp(y[:,0],py,px)[:,None]
under=248+(x-440)/(150-440)*(445-248)          # underside of the lower tail, above the shoulder
cut=(x<edge)&(y>=py[0])&((y<under)|(y<262))&(x<470)
al=a[...,3].astype(float)*(1-np.array(Image.fromarray((cut*255).astype('uint8')).filter(ImageFilter.GaussianBlur(.7)))/255.)
a[...,3]=al.astype('uint8'); a[cut]=0
exec(open('clean.py').read().split('# boxes')[0].split('import deque')[1].join(['from collections import deque','']))
lab,c=pieces(a[...,3]>60); a[(lab!=int(np.argmax(c)))]=0
Image.fromarray(a).save('ref/front_up.png')
