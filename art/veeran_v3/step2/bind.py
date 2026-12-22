# Weights for the 65-bone rig from the MPFB weights. glTF axes.
import numpy as np
def weights(P):
    r=np.load('rigw.npz'); B=np.load('base.npz')['isbody']; W0=r['W'][B]; nm=list(r['names']); names=[n for n in nm if n!='Root']; W=np.stack([W0[:,nm.index(n)] for n in names],1).astype(float); W[:,names.index('pelvis')]+=W0[:,nm.index('Root')]
    s=[names.index('spine_0%d'%i) for i in(1,2,3)]; S=W[:,s].sum(1); y=P[:,1]; sm=lambda a,b:(lambda t:t*t*(3-2*t))(np.clip((y-a)/(b-a),0,1)); a,b=sm(1.09,1.21),sm(1.20,1.34); W[:,s[0]]=S*(1-a); W[:,s[1]]=S*a*(1-b); W[:,s[2]]=S*a*b
    for q in('_l','_r'): i=names.index('thumb_01'+q); W[:,i]*=1+2.0*np.clip((W[:,i]-.3)/.3,0,1)      # firm thumb root
    W/=W.sum(1,keepdims=True); names=['Head' if n=='head' else n for n in names]; weights.names=names; return W
