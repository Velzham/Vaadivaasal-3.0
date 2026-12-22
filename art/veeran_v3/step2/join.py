# Join body, head parts and clothes to the 65-bone rig of the game player. New file; the source files stay.
import sys,json,struct,io,copy; import numpy as np; from g import *; from bind import weights
SRC='/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0/rigs/player_rig.glb'; dst=sys.argv[1]
g=G(SRC); j=g.j; h=G('veeran_v3.glb'); by={x['name']:i for i,x in enumerate(j['nodes']) if 'name' in x}; nm=g.names(); Wd=g.world(); GR={n:Wd[by[n]] for n in nm}

for x in h.j['nodes']:
    if 'mesh' in x: h.j['meshes'][x['mesh']]['name']=x['name']
b=np.load('body.npz'); ax=lambda p:np.stack([p[:,0],p[:,2],-p[:,1]],1); P=ax(b['P']); WB=weights(P); NB=weights.names; C=np.load('cloth.npz'); jt=np.load('joints.npz'); JH=dict(zip(jt['names'],jt['head'])); JT=dict(zip(jt['names'],jt['tail']))
sm=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
# ---- scarf bones: children of Head
A2=j['accessors']; kn=next(m for m in h.j['meshes'] if m['name'].startswith('Knot')); kv=h.get(kn['primitives'][0]['attributes']['POSITION']); kc=kv.mean(0); print('knot',kc.round(3))
un=lambda v:np.array(v,float)/np.linalg.norm(v)
TAIL={'a':(un([-.55,-.10,-.83]),.40),'b':(un([-.12,-.72,-.68]),.36)}; joints=list(nm); GS={}
sk=j['skins'][0]; ib=[np.linalg.inv(GR[n]) for n in nm]; ib=[g.ibm()[i] for i in range(len(nm))]; ch=[]
for q,(d,L) in TAIL.items():
    prev='Head'; Gp=GR['Head']
    for i in range(3):
        n=f'scarf_{q}_0{i+1}'; Gm=np.eye(4); Gm[:3,3]=kc+d*(L*i/3+.004); loc=np.linalg.inv(Gp)@Gm; node=dict(name=n,translation=loc[:3,3].tolist())
        R=loc[:3,:3]; w=np.sqrt(max(0,1+np.trace(R)))/2; node['rotation']=[(R[2,1]-R[1,2])/(4*w),(R[0,2]-R[2,0])/(4*w),(R[1,0]-R[0,1])/(4*w),w]
        j['nodes'].append(node); by[n]=len(j['nodes'])-1; j['nodes'][by[prev]].setdefault('children',[]).append(by[n]); joints.append(n); GS[n]=Gm; ib.append(np.linalg.inv(Gm)); prev=n; Gp=Gm
sk['joints']=[by[n] for n in joints]; ji={n:i for i,n in enumerate(joints)}
# ---- new binary: keep only animation data
old=j['meshes']; j['meshes']=[]; j['materials']=[];j['textures']=[];j['images']=[];j['samplers']=[dict(magFilter=9729,minFilter=9987)]
rm=[i for i,x in enumerate(j['nodes']) if 'mesh' in x]; 
for x in j['nodes']:
    if 'children' in x: x['children']=[c for c in x['children'] if c not in rm]; 
    if 'children' in x and not x['children']: del x['children']
mp={};nn=[]
for i,x in enumerate(j['nodes']):
    if i not in rm: mp[i]=len(nn); nn.append(x)
for x in nn:
    if 'children' in x: x['children']=[mp[c] for c in x['children']]
for s in j['scenes']: s['nodes']=[mp[c] for c in s['nodes'] if c in mp]
for a in j['animations']:
    for c in a['channels']: c['target']['node']=mp[c['target']['node']]
sk['joints']=[mp[c] for c in sk['joints']]
if 'skeleton' in sk: sk['skeleton']=mp[sk['skeleton']]
j['nodes']=nn; by={x['name']:i for i,x in enumerate(nn) if 'name' in x}; arm=next(i for i,x in enumerate(nn) if by.get('root') in x.get('children',[]))
BIN=bytearray(); acc=[];bvs=[]
def add(arr,kind,target=None,mm=False):
    arr=np.ascontiguousarray(arr); 
    while len(BIN)%4: BIN.append(0)
    bv=dict(buffer=0,byteOffset=len(BIN),byteLength=arr.nbytes); BIN.extend(arr.tobytes()); 
    if target: bv['target']=target
    bvs.append(bv); a=dict(bufferView=len(bvs)-1,componentType={np.dtype('f4'):5126,np.dtype('u4'):5125,np.dtype('u1'):5121}[arr.dtype],count=len(arr),type=kind)
    if mm: a['min']=np.atleast_1d(arr.min(0)).astype(float).tolist(); a['max']=np.atleast_1d(arr.max(0)).astype(float).tolist()
    acc.append(a); return len(acc)-1
def blob(x):
    while len(BIN)%4: BIN.append(0)
    bvs.append(dict(buffer=0,byteOffset=len(BIN),byteLength=len(x))); BIN.extend(x); return len(bvs)-1
def texture(x,mime): j['images'].append(dict(bufferView=blob(x),mimeType=mime)); j['textures'].append(dict(source=len(j['images'])-1,sampler=0)); return len(j['textures'])-1
def material(n,tex=None,col=None,rough=.9):
    p=dict(metallicFactor=0,roughnessFactor=rough); 
    if tex is not None: p['baseColorTexture']=dict(index=tex)
    if col: p['baseColorFactor']=col
    j['materials'].append(dict(name=n,doubleSided=True,pbrMetallicRoughness=p)); return len(j['materials'])-1
MT={}
for m in h.j['materials']:
    im=h.j['images'][h.j['textures'][m['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]; bv=h.j['bufferViews'][im['bufferView']]; o=bv.get('byteOffset',0); MT[m['name']]=material(m['name'],texture(bytes(h.bin[o:o+bv['byteLength']]),im['mimeType']),None,m['pbrMetallicRoughness'].get('roughnessFactor',1))
from PIL import Image
def png(f): q=io.BytesIO(); Image.open(f).convert('RGB').save(q,'PNG'); return texture(q.getvalue(),'image/png')
MT['Vest']=material('Vest',png('t_vest.png')); MT['Shorts']=material('Shorts',png('t_shorts.png')); MT['Bead']=material('Bead',None,[.045,.018,.012,1],.75)
REP={}
def full(w,names): f=np.zeros((len(w),len(joints))); f[:,[ji[n] for n in names]]=w; return f
def prim(v,n,uv,f,t,mat):
    k=np.argsort(-f,axis=1)[:,:4]; q=np.take_along_axis(f,k,1).astype('f4'); q[q<.004]=0; q/=q.sum(1,keepdims=True); k=k.astype('u1'); k[q==0]=0
    a=dict(POSITION=add(v.astype('f4'),'VEC3',34962,True),NORMAL=add(n.astype('f4'),'VEC3',34962),TEXCOORD_0=add(uv.astype('f4'),'VEC2',34962),JOINTS_0=add(k,'VEC4',34962),WEIGHTS_0=add(q,'VEC4',34962)); return dict(attributes=a,indices=add(t.astype('u4').reshape(-1,1),'SCALAR',34963),material=mat)
def mesh(name,prims): j['meshes'].append(dict(name=name,primitives=prims)); j['nodes'].append(dict(name=name,mesh=len(j['meshes'])-1,skin=0)); nn[arm]['children'].append(len(j['nodes'])-1); REP[name]=sum(acc[p['indices']]['count']//3 for p in prims)
head=lambda n:(lambda f:(f.__setitem__((slice(None),ji['Head']),1.),f)[1])(np.zeros((n,len(joints))))
FQ=b['F']; ctr={}; hid=C['hid']; hs={tuple(np.round(P[[i for i in f if i>=0]].mean(0),6)) for f,x in zip(FQ,hid) if x}
hset=set(); 
for f,x in zip(FQ,hid):
    if x: hset|={frozenset(int(i) for i in f if i>=0)}
key={}
for i,p in enumerate(P): key.setdefault(tuple(np.round(p*2e5).astype(int)),i)
FB=full(WB,NB); vmap_all=[]
for m in h.j['meshes']:
    n0=m['name'].split('.')[0]; ps=[]
    for p in m['primitives']:
        a=p['attributes']; v=h.get(a['POSITION']);n=h.get(a['NORMAL']);u=h.get(a['TEXCOORD_0']);t=h.get(p['indices']).reshape(-1,3).astype(int); mt=MT[h.j['materials'][p['material']]['name']]
        if n0=='Body':
            vm=np.concatenate([((v[s:s+500,None]-P[None])**2).sum(2).argmin(1) for s in range(0,len(v),500)]); assert np.abs(P[vm]-v).max()<1e-4; vmap_all.append(vm); f=FB[vm]
            hv=[s for s in hset]; quad={}
            for s in hv:
                for i in s: quad.setdefault(i,[]).append(s)
            keep=np.array([not any(all(int(vm[i]) in s for i in q) for s in quad.get(int(vm[q[0]]),[])) for q in t]); t=t[keep]
        else: f=head(len(v))
        ps.append(prim(v,n,u,f,t,mt))
    mesh('VV_'+n0,ps)
for n,m in(('vest','Vest'),('shorts','Shorts')): mesh('VV_'+m,[prim(C[n+'_p'],C[n+'_n'],C[n+'_uv'],full(C[n+'_w'],NB),C[n+'_t'],MT[m])])
# ---- bracelets: two bead strings on the right wrist
c0=JH['hand_r'];d=un(c0-JH['lowerarm_r']); e1=un(np.cross(d,[0,0,1])); e2=np.cross(d,e1); V=[];N_=[];T=[];Fb=[]; la=WB[:,[NB.index('lowerarm_r'),NB.index('hand_r')]].sum(1)>.5
for off,rb in((-.026,.0042),(-.015,.0048)):
    c=c0+d*off; m=la&(np.abs((P-c)@d)<.010); q=P[m]-c; aa=np.arctan2(q@e2,q@e1); rr=np.hypot(q@e2,q@e1); cen=(q@e1).min()/2+(q@e1).max()/2,(q@e2).min()/2+(q@e2).max()/2; q=q-cen[0]*e1-cen[1]*e2; c=c+cen[0]*e1+cen[1]*e2; ra=(np.ptp(q@e1)/2,np.ptp(q@e2)/2); K=20
    wr=FB[m].mean(0); 
    for i in range(K):       # low-poly beads
        a=2*np.pi*i/K; ctr_=c+e1*np.cos(a)*(ra[0]+rb*.5)+e2*np.sin(a)*(ra[1]+rb*.5)+d*.0012*np.sin(a*3); o=len(V); r2=rb*1.12
        for (x,y,z) in ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)): k_=np.array([x,y,z],float); V.append(ctr_+k_*r2); N_.append(k_)
        for x in(0,1):
            for y in(2,3):
                for z in(4,5): T.append([o+x,o+y,o+z] if (x+(y-2)+(z-4))%2==0 else [o+x,o+z,o+y])
        # a midpoint ring makes the bead round
    Fb+= [wr]*(K*6)
def round_(V,N_,T,Fb):
    V=list(V);N_=list(N_);Fb=list(Fb); cut={}; out=[]
    def mid(a,b,c_):
        k=(min(a,b),max(a,b))
        if k not in cut: n=un(N_[a]+N_[b]); o=(V[a]-N_[a]*np.linalg.norm(V[a]-c_)); V.append(c_+n*np.linalg.norm(V[a]-c_)); N_.append(n); Fb.append(Fb[a]); cut[k]=len(V)-1
        return cut[k]
    for a,b_,c in T:
        c_=np.mean([V[i] for i in range(a//6*6,a//6*6+6)],0); x,y,z=mid(a,b_,c_),mid(b_,c,c_),mid(c,a,c_); out+=[[a,x,z],[x,b_,y],[z,y,c],[x,y,z]]
    return np.array(V),np.array(N_),np.array(out),np.array(Fb)
V,N_,T,Fb=round_(V,N_,T,Fb); mesh('VV_Bracelet',[prim(V,N_,np.zeros((len(V),2)),Fb,T,MT['Bead'])])
# ---- scarf tails
rng=np.random.default_rng(8); V=[];U=[];T=[];Fb=[];nr,nc=15,10
for q,(d,L) in TAIL.items():
    side=un(np.array([0,1,0])-d*d[1]); nrm=np.cross(d,side); sg=1 if q=='a' else -1; o=len(V); rag=rng.uniform(.0,1,nc+1); rag=np.where(rag>.5,.02+.05*rag,.08+.30*rag)+rng.uniform(0,.05,nc+1)
    for i in range(nr+1):
        t=i/nr
        for k in range(nc+1):
            w=k/nc*2-1; tt=t*(1-rag[k]*sm(.72,1,t)*1.1); s=tt*L; wd=.010+.050*sm(0,.75,tt); wave=.020*np.sin(tt*6.5+.6*sg)*sm(.05,.5,tt); fold=.006*np.sin(w*5+tt*5)*sm(0,.3,tt)+.0025*np.sin(w*11-tt*7)
            V.append(kc+d*(s+.004)+side*(w*wd+.022*sg*np.sin(tt*3.0)*tt)+nrm*(wave+fold)); U.append((tt*.8+.05+(.1 if q=='b' else 0),k/nc)); r=np.zeros(len(joints)); a,b_=sm(L/3-.05,L/3+.05,s),sm(2*L/3-.05,2*L/3+.05,s); r[ji[f'scarf_{q}_01']]=1-a; r[ji[f'scarf_{q}_02']]=a*(1-b_); r[ji[f'scarf_{q}_03']]=a*b_; Fb.append(r)
    for i in range(nr):
        for k in range(nc): x=o+i*(nc+1)+k; T+=[[x,x+1,x+nc+2],[x,x+nc+2,x+nc+1]]
V=np.array(V);T=np.array(T); fn=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); NN=np.zeros_like(V)
for i in range(3): np.add.at(NN,T[:,i],fn)
NN/=np.maximum(np.linalg.norm(NN,axis=1,keepdims=True),1e-12); mesh('VV_ScarfTails',[prim(V,NN,np.array(U),np.array(Fb),T,MT['Cloth'])])
# ---- animation data, with new finger tracks round the new knuckles
FN=('index','middle','ring','pinky','thumb'); K={f:[JH[f'{f}_0{i}_l'] for i in(1,2,3)] for f in FN}; json.dump({'knuckles':{f:[np.round(p,4).tolist() for p in K[f]] for f in K}},open('digits_v3.json','w'))
def R(a,deg): a=un(a); t=np.radians(deg); k=np.array([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0]]); return np.eye(3)+np.sin(t)*k+(1-np.cos(t))*k@k
def quat(m): w=np.sqrt(max(1e-12,1+np.trace(m)))/2; return np.array([(m[2,1]-m[1,2])/(4*w),(m[0,2]-m[2,0])/(4*w),(m[1,0]-m[0,1])/(4*w),w])
def digits(s,cu,th):
    sg=1 if s=='_l' else -1; o={}
    for f in K:
        T_=np.eye(4); prev=GR['hand'+s]
        for i in range(3): k=K[f][i]*[sg,1,1]; r=R((0,0,1),-sg*cu[i]) if f!='thumb' else R((1,.35*sg,0),th*(.5,.9,.8)[i]); m=np.eye(4); m[:3,:3]=r; m[:3,3]=k-r@k; T_=T_@m; n=f'{f}_0{i+1}{s}'; G_=T_@GR[n]; o[n]=np.linalg.inv(prev)@G_; prev=G_
    return o
CURL={'Sprint_Loop':((58,62,40),26),'Jog_Fwd_Loop':((44,46,30),20),'Roll':((40,40,26),16),'Push_Loop':((-10,0,0),-4),'Death01':((10,12,8),4),'Dance_Loop':((4,8,6),2),'Hit_Chest':((34,34,22),14)}
cache={}
def copyacc(i):
    if i not in cache: a=A2[i]; cache[i]=add(np.array(g.view(i)[0]).reshape(a['count'],-1),a['type'],None,'min' in a); 
    if 'normalized' in A2[i]: acc[cache[i]]['normalized']=A2[i]['normalized']
    return cache[i]
# The clips roll both arms half a turn about their own axis (all but Push_Loop). Take the roll out. Joint positions do not move.
def turn(n,s): a=un(GR['lowerarm'+s][:3,3]-GR['upperarm'+s][:3,3]) if n=='upperarm' else un(GR['hand'+s][:3,3]-GR['lowerarm'+s][:3,3]); q=GR[n+s][:3,:3]; return q.T@R(a,180)@q
def qm(q): x,y,z_,w=q/np.linalg.norm(q); return np.array([[1-2*(y*y+z_*z_),2*(x*y-z_*w),2*(x*z_+y*w)],[2*(x*y+z_*w),1-2*(x*x+z_*z_),2*(y*z_-x*w)],[2*(x*z_-y*w),2*(y*z_+x*w),1-2*(x*x+y*y)]])
def quat2(m):
    K_=np.array([[m[0,0]-m[1,1]-m[2,2],m[0,1]+m[1,0],m[0,2]+m[2,0],m[2,1]-m[1,2]],[m[0,1]+m[1,0],m[1,1]-m[0,0]-m[2,2],m[1,2]+m[2,1],m[0,2]-m[2,0]],[m[0,2]+m[2,0],m[1,2]+m[2,1],m[2,2]-m[0,0]-m[1,1],m[1,0]-m[0,1]],[m[2,1]-m[1,2],m[0,2]-m[2,0],m[1,0]-m[0,1],np.trace(m)]]); return np.linalg.eigh(K_)[1][:,-1]
UP={'upperarm':None,'lowerarm':'upperarm','hand':'lowerarm'}
def unroll(n,y):
    b_,s=n[:-2],n[-2:]; C_=turn(b_,s); Q=np.eye(3) if UP[b_] is None else turn(UP[b_],s).T; o=np.array([quat2(Q@qm(q)@C_) for q in y])
    for i in range(1,len(o)): o[i]*=1 if o[i]@o[i-1]>=0 else -1
    return o.astype('f4')
z=add(np.zeros((1,1),'f4'),'SCALAR',None,True)
for a in j['animations']:
    cu,tb=CURL.get(a['name'],((16,18,12),8)); D={**digits('_l',cu,tb),**digits('_r',cu,tb)}; S=[]
    for c in a['channels']:
        n=nn[c['target']['node']]['name']; p=c['target']['path']; s=a['samplers'][c['sampler']]
        if n in D and p in('rotation','translation'): m=D[n]; S.append(dict(input=z,output=add((quat(m[:3,:3]) if p=='rotation' else m[:3,3]).astype('f4')[None],'VEC4' if p=='rotation' else 'VEC3'),interpolation='LINEAR'))
        elif n[:-2] in UP and p=='rotation' and a['name']!='Push_Loop': assert s.get('interpolation','LINEAR')!='CUBICSPLINE'; S.append(dict(input=copyacc(s['input']),output=add(unroll(n,g.get(s['output'])),'VEC4'),interpolation=s.get('interpolation','LINEAR')))
        else: S.append(dict(input=copyacc(s['input']),output=copyacc(s['output']),interpolation=s.get('interpolation','LINEAR')))
        c['sampler']=len(S)-1
    a['samplers']=S
sk['inverseBindMatrices']=add(np.stack(ib).transpose(0,2,1).reshape(-1,16).astype('f4'),'MAT4'); j['accessors']=acc; j['bufferViews']=bvs
while len(BIN)%4: BIN.append(0)
j['buffers']=[dict(byteLength=len(BIN))]; js=json.dumps(j,separators=(',',':')).encode(); js+=b' '*(-len(js)%4)
open(dst,'wb').write(struct.pack('<III',0x46546C67,2,28+len(js)+len(BIN))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(BIN),0x4E4942)+bytes(BIN)); print(dst,28+len(js)+len(BIN),'bytes; tris',REP,sum(REP.values()),'joints',len(joints))
