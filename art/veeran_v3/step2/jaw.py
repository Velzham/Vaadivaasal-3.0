# Fit the lower face to the OUTLINES traced from the side and front references. Vertex order is not changed.
# mm, y = forwards from the base of the nose, z = up from the eye line
SIDE=[(2,-5),(9.7,-22.5),(19.4,-43.3),(16,-51),(0,-54.7),(1,-65),(-5.5,-72),(-5.5,-78),(-17,-89),(-14,-98.8),(-18,-111),(-30,-114.5),(-52.7,-110.5),(-71.7,-106.7),(-74.5,-112.6),(-80,-131.7)]
JAW=np.array([(0,-24,-115.5),(10,-26,-115),(18,-32,-113.5),(27.7,-50,-106.6),(32,-60,-102),(41,-75,-93),(49,-87,-85),(55,-95,-79),(62,-111,-66)],float)   # half width, y, z of the jaw edge
CHEEK=[(77,-23.5),(74,-38),(70,-51)]
mid=np.load('mid.npy'); _ez=np.mean([P[eg[f'helper-{q}-eye']][:,2].mean() for q in 'lr']); sy_=P[mid[1],1]
def mm(p): return np.stack([p[...,0]*1000,-(p[...,1]-sy_)*1000,(p[...,2]-_ez)*1000],-1)
# smooth one-direction scalings only: they keep the round 1 chin and jaw detail and cannot pinch
q=mm(P); hd=B&(q[:,2]>-190)&(np.abs(q[:,0])<100)&(q[:,1]>-135); x_,y_,z_=q.T.copy(); sm_=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
def curve_(z,pts,s=4.):      # smoothed polyline
    zz=np.arange(-220,60,1.); a=np.interp(zz,[p[0] for p in pts],[p[1] for p in pts]); k=np.exp(-.5*(np.arange(-15,16)/s)**2); a=np.convolve(np.pad(a,15,'edge'),k/k.sum(),'valid'); return np.interp(z,zz,a)
back=curve_(z_,[(-175,0),(-150,-6),(-122,-11),(-108,-10),(-100,-9),(-91,-6),(-80,-2),(-67,1),(-50,0),(-40,4),(-22,4),(-5,0)])
yn=y_+back*np.where(z_>-50,np.exp(-(x_/16)**2),sm_(-112,-18,y_)**.8*1.0)
sx=curve_(z_,[(-150,1),(-128,.92),(-116,.86),(-106,.84),(-93,.84),(-80,.88),(-68,.92),(-50,.97),(-20,1)]); fw=sm_(-112,-84,y_)
xn=x_*(1+(sx-1)*fw)
under=np.exp(-((y_+72)/24)**2)*np.exp(-(x_/42)**2)*sm_(-106,-119,z_)*(1-sm_(-125,-160,z_)) if False else np.exp(-((y_+72)/24)**2)*np.exp(-(x_/42)**2)*sm_(106,119,-z_)*(1-sm_(128,165,-z_))
zn=z_+11*under-3.6*np.exp(-((z_+46)/10)**2)*np.exp(-(x_/20)**2)*(y_>-30); yn=yn-6*np.exp(-(x_/40)**2)*np.exp(-((z_+138)/20)**2)*(y_>-105)*sm_(-105,-85,y_)
P=P.copy(); P[hd]=np.stack([xn/1000,sy_-yn/1000,zn/1000+_ez],1)[hd]
print('OUT outline check (mine | reference)',[(tuple(a.round(0)),b) for a,b in zip(mm(P[mid])[:,1:],[SIDE[k] for k in(2,4,5,7,8,9,11)])])
