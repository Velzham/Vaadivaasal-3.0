# Build rigs/player_rig.glb from a copy of Veeran.glb. Bones, hierarchy, rest pose and body motion stay as they are.
import sys,struct,json,io,copy; from man_vol import *; from mtop import comps,edges; from PIL import Image
dst=sys.argv[1]; v,sample,P,t,g,B,w=main('man_w.npz'); nm=g.names(); ji={n:i for i,n in enumerate(nm)}; j=g.j
by={x['name']:i for i,x in enumerate(j['nodes']) if 'name' in x}; Wr=g.world(); GR={n:Wr[by[n]] for n in nm}; J={n:GR[n][:3,3] for n in nm}
full=np.zeros((len(P),len(nm))); 
for k,b in enumerate(B): full[:,ji[b]]=w[:,k]
# ---------------------------------------------------------------- fingers. Knuckles measured on the mesh, left hand; right is mirrored.
K={'index':[(.372,.835,.036),(.360,.787,.033),(.325,.768,.030),(.295,.758,.029)],'middle':[(.370,.830,.010),(.362,.785,.008),(.330,.764,.005),(.300,.750,.002)],'ring':[(.372,.830,-.014),(.364,.785,-.016),(.335,.763,-.020),(.308,.750,-.022)],'pinky':[(.372,.828,-.038),(.362,.788,-.040),(.342,.774,-.042),(.322,.766,-.043)],'thumb':[(.332,.852,.034),(.314,.835,.046),(.303,.818,.052),(.292,.802,.056)]}
def knuckles(f,s): return [np.array(p)*([1,1,1] if s=='_l' else [-1,1,1]) for p in K[f]]
for s in ('_l','_r'):
    sg=1 if s=='_l' else -1; x=P[:,0]*sg; y,z=P[:,1],P[:,2]; hand=(x>.27)&(y<.875)&(y>.72); th=hand&(y>.797)&(x<.334)&(z>.02)
    zc={f:np.interp(y,[.76,.835],[K[f][2][2],K[f][0][2]]) for f in('index','middle','ring','pinky')}; pick=np.stack([abs(z-zc[f]) for f in zc],1).argmin(1)
    for q,f in enumerate(('index','middle','ring','pinky','thumb')):
        m=th if f=='thumb' else hand&~th&(pick==q); p=P[m]; k=np.array(knuckles(f,s)); best=np.full(len(p),9.); arc=np.zeros(len(p)); a0=0
        for i in range(3):
            u=k[i+1]-k[i]; L=np.linalg.norm(u); raw=((p-k[i])@u)/L; c=np.clip(raw,0,L); d=np.linalg.norm(p-k[i]-c[:,None]*u/L,axis=1); h=d<best; arc[h]=(a0+(raw if i==0 else c))[h]; best[h]=d[h]; a0+=L
        l1=np.linalg.norm(k[1]-k[0]); l2=l1+np.linalg.norm(k[2]-k[1]); r=.012 if f!='thumb' else .010
        a=sm(arc,-r,r); b=sm(arc,l1-.009,l1+.009); c=sm(arc,l2-.008,l2+.008); own=full[m].copy(); share=1.0; row=own*(1-a)[:,None]; row[:,ji[f+'_01'+s]]+=a*(1-b); row[:,ji[f+'_02'+s]]+=a*b*(1-c); row[:,ji[f+'_03'+s]]+=a*b*c; full[m]=row
def top4(f):
    k=np.argsort(-f,axis=1)[:,:4]; q=np.take_along_axis(f,k,1).astype(np.float32); q[q<.004]=0; q/=q.sum(1,keepdims=True); k=k.copy(); k[q==0]=0; return k,q
# ---------------------------------------------------------------- shoulders: smooth surface, torn skin pressed onto it, a skin layer below the holes
pr=next(m for m in j['meshes'] if m['name']=='SuperHero_Male')['primitives'][0]; at=pr['attributes']; UV=g.get(at['TEXCOORD_0']); NO=g.get(at['NORMAL'])
bv=j['bufferViews'][j['images'][j['textures'][j['materials'][pr['material']]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]['bufferView']]; im=np.asarray(Image.open(io.BytesIO(bytes(g.bin[bv['byteOffset']:bv['byteOffset']+bv['byteLength']]))).convert('RGB')).astype(float)
def tex(u): return im[np.clip((u[:,1]%1*im.shape[0]).astype(int),0,im.shape[0]-1),np.clip((u[:,0]%1*im.shape[1]).astype(int),0,im.shape[1]-1)]
col=tex(UV); skin=(col[:,0]>col[:,2]*1.35)&(col[:,0]>50); print('skin share',skin.mean().round(2))
arms=[ji[q+z] for q in('clavicle','upperarm','lowerarm','hand') for z in('_l','_r')]; trunk_=[ji[q] for q in('pelvis','spine_01','spine_02','spine_03','thigh_l','thigh_r')]
def share(P_,full_,isarm):
    # bare skin beside the trunk is arm, cloth is trunk; both blend again at the armpit
    x=abs(P_[:,0]); y=P_[:,1]; zone=(x>.16)&(y>.95)&(y<1.40); a=zone&isarm; f=np.where(a,sm(y,1.27,1.40),1.0); lost=full_[:,trunk_].sum(1)*(1-f); full_[:,trunk_]*=f[:,None]
    for z,g_ in(('_l',1),('_r',-1)): m=P_[:,0]*g_>0; lo=sm(-y,-1.15,-1.11); full_[m,ji['upperarm'+z]]+=(lost*(1-lo))[m]; full_[m,ji['lowerarm'+z]]+=(lost*lo)[m]
    b=zone&~isarm&(x<.24); f=np.where(b,sm(y,1.22,1.36),1.0); lost=full_[:,arms].sum(1)*(1-f); full_[:,arms]*=f[:,None]; lo=sm(y,1.14,1.28); full_[:,ji['spine_01']]+=lost*(1-lo); full_[:,ji['spine_02']]+=lost*lo
zn=np.where((abs(P[:,0])>.15)&(P[:,1]>.93)&(P[:,1]<1.42))[0]; near_=np.stack([((P[zn]-p)**2).sum(1).argpartition(24)[:24] for p in P[zn]]); isarm=np.zeros(len(P),bool); frac=skin[zn][near_].mean(1); isarm[zn]=(skin[zn]&(frac>.25))|(frac>.72); isarm|=(abs(P[:,0])>.25)&(P[:,1]>.9)&(P[:,1]<1.42); share(P,full,isarm)
hh=.006; V2=Vol(P,t,hh); so=V2.solid(.009)|(V2.solid(.03)&(V2.centre()[...,1]>1.33)); so=~flood(~so)
def surface(so,vol):
    f=[]; vid={}; out=[]
    def vi(c):
        if c not in vid: vid[c]=len(out); out.append(c)
        return vid[c]
    box=np.argwhere(so)
    for ax in range(3):
        for d in(1,-1):
            o=so&~shift(so,ax,-d); 
            for c in np.argwhere(o):
                a,b=(ax+1)%3,(ax+2)%3; e=[(0,0),(1,0),(1,1),(0,1)]; e=e if d>0 else e[::-1]; q=[]
                for (i,k) in e: r=list(c); r[ax]+=1 if d>0 else 0; r[a]+=i; r[b]+=k; q.append(vi(tuple(r)))
                f.append(q)
    return vol.lo+(np.array(out)-.5)*vol.h,np.array(f)
cut=V2.centre(); keep=so&(cut[...,1]>1.05); S,F=surface(keep,V2)
e=np.concatenate([F[:,[i,(i+1)%4]] for i in range(4)]); dg=np.bincount(e[:,0],minlength=len(S)).astype(float)
def lap(x): return np.stack([np.bincount(e[:,0],x[e[:,1],i],len(x)) for i in range(3)],1)/dg[:,None]
for i in range(34): S+=.5*(lap(S)-S); S-=.52*(lap(S)-S) if i<30 else 0
tn=np.cross(S[F[:,2]]-S[F[:,0]],S[F[:,3]]-S[F[:,1]]); N=np.stack([np.bincount(F.ravel(),np.repeat(tn[:,i],4),len(S)) for i in range(3)],1); N/=np.linalg.norm(N,axis=1,keepdims=True)
drop=np.zeros(len(t),bool); Pn=P.copy(); Nn=NO.astype(float).copy(); patchV=[];patchN=[];patchU=[];patchF=[]
for s in ('_l','_r'):
    sg=1 if s=='_l' else -1; c=np.array((sg*.225,1.375,-.02)); r=np.linalg.norm((P-c)/[1,1.15,1],axis=1); m=np.where(skin&(r<.135)&(P[:,0]*sg>.12))[0]; a=1-sm(r[m],.095,.135)
    q=np.where(np.linalg.norm(S-c,axis=1)<.27)[0]; k=np.stack([((S[q]-p)**2).sum(1).argsort()[:5] for p in P[m]]); wt=1/(np.sqrt(((S[q][k]-P[m][:,None])**2).sum(2))+.002); wt/=wt.sum(1,keepdims=True); n=(N[q][k]*wt[...,None]).sum(1); n/=np.linalg.norm(n,axis=1,keepdims=True)
    b=(S[q][k]*wt[...,None]).sum(1); d=((P[m]-b)*n).sum(1); dd=np.median(d[abs(d)<.012]); print(s,'skin moved',len(m),'offset',dd.round(4),'p95 push',np.percentile(abs(d-dd),95).round(4))
    Pn[m]=P[m]-(a*(d-dd))[:,None]*n; nn=Nn[m]*(1-a)[:,None]+n*a[:,None]; Nn[m]=nn/np.linalg.norm(nn,axis=1,keepdims=True)
    near=np.where((r<.24)&(P[:,0]*sg>.1))[0]; maj=np.zeros(len(P)); maj[near]=[skin[near[((P[near]-p)**2).sum(1).argpartition(60)[:60]]].mean() for p in P[near]]
    drop|=((maj>.55)&(r<.112)&(P[:,0]*sg>.17))[t].all(1)
    bary=[(i/7,k_/7,1-(i+k_)/7) for i in range(8) for k_ in range(8-i)]; cand=np.where(((maj>.3)&(r<.2)&(P[:,0]*sg>.165))[t].all(1))[0]; tc=np.full(len(t),255.); tc[cand]=np.minimum.reduce([tex(np.einsum('tkc,k->tc',UV[t[cand]],np.array(b_)))[:,0] for b_ in bary])
    drop|=(((maj>.5)|((maj>.3)&(P[:,0]*sg>.2)))&(r<.2)&(P[:,0]*sg>.165))[t].all(1)&(tc<66)
    fc=S[F].mean(1); fm=np.where((np.linalg.norm((fc-c)/[1,1.15,1],axis=1)<.205)&(fc[:,0]*sg>.165))[0]; cc=col[skin&(r<.17)]; md=np.median(cc,0); sk=np.where(skin&(r<.17)&(np.abs(col-md).max(1)<16))[0]; print('median skin',md,'samples',len(sk),'of',len(cc))
    reg=np.where(((maj>.3)&(r<.23)&(P[:,0]*sg>.165))[t].all(1)&~drop)[0]; tc_=Pn[t[reg]]; ct=tc_.mean(1); nn_=np.cross(tc_[:,1]-tc_[:,0],tc_[:,2]-tc_[:,0]); nn_/=np.maximum(np.linalg.norm(nn_,axis=1,keepdims=True),1e-12); qs=np.where(np.linalg.norm(S-c,axis=1)<.29)[0]; no_=np.stack([N[qs[((S[qs]-p)**2).sum(1).argmin()]] for p in ct]); fl=(nn_*no_).sum(1)<.2; drop[reg[fl]]=True; print('inward triangles hidden',int(fl.sum()))
    # skin tube inside the upper arm
    tub=[]
    for y_ in (1.335,1.30,1.26,1.22,1.18,1.14,1.10):
        q_=P[isarm&(abs(P[:,1]-y_)<.014)&(P[:,0]*sg>.18)]*[sg,1,1]; x0,x1=np.percentile(q_[:,0],[6,95]); z0,z1=np.percentile(q_[:,2],[5,95]); tub.append((y_,(x0+x1)/2,(z0+z1)/2,(x1-x0)/2*.86,(z1-z0)/2*.86))
    print('tube',np.round(tub,3).tolist())
    na=20; ring=[]
    for y_,cx,cz,rx,rz in tub:
        a_=np.arange(na)*2*np.pi/na; ring.append((np.stack([sg*(cx+np.cos(a_)*rx*.93),np.full(na,y_),cz+np.sin(a_)*rz*.93],1),np.stack([sg*np.cos(a_),np.zeros(na),np.sin(a_)],1)))
    um=UV[sk[np.abs(col[sk]-md).sum(1).argmin()]]
    for h_ in range(len(tub)-1):
        for a_ in range(na):
            b_=(a_+1)%na; i0=len(patchV); qd=[(h_,a_),(h_,b_),(h_+1,b_),(h_+1,a_)]
            for (x_,y_) in qd: patchV.append(ring[x_][0][y_]); patchN.append(ring[x_][1][y_]); patchU.append(um)
            fcs=[[i0,i0+1,i0+2],[i0,i0+2,i0+3]]; v0,v1,v2=(np.array(patchV[i0+z_]) for z_ in range(3)); 
            patchF+= fcs if np.cross(v1-v0,v2-v0)@patchN[i0]>0 else [q_[::-1] for q_ in fcs]
    fnn=np.cross(S[F[fm,2]]-S[F[fm,0]],S[F[fm,3]]-S[F[fm,1]]); fnn/=np.linalg.norm(fnn,axis=1,keepdims=True); fm=fm[(fc[fm,1]>1.345)|((fc[fm,0]*sg>.225)&(fnn[:,0]*sg>-.25))]
    for fi in fm:
        i0=len(patchV); u=UV[sk[((P[sk]-fc[fi])**2).sum(1).argmin()]]; 
        for vi_ in F[fi]: patchV.append(S[vi_]+N[vi_]*(dd-.0025*sm(np.linalg.norm((S[vi_]-c)/[1,1.15,1]),.085,.112))); patchN.append(N[vi_]); patchU.append(u)
        patchF+= [[i0,i0+1,i0+2],[i0,i0+2,i0+3]]
nskin=len(patchV); cl=np.where(~skin&~isarm&(abs(P[:,0])<.2)&(P[:,1]>1.0)&(P[:,1]<1.3))[0]; cmd=np.median(col[cl],0); uc=UV[cl[np.abs(col[cl]-cmd).sum(1).argmin()]]; na=36; ring=[]
for y_ in np.arange(.99,1.372,.03):
    q_=P[~isarm&(abs(P[:,1]-y_)<.016)&(abs(P[:,0])<.215)]; x1=np.percentile(abs(q_[:,0]),96)*.95; z0,z1=np.percentile(q_[:,2],[4,96]); zc,rz=(z0+z1)/2,(z1-z0)/2*.9; a_=np.arange(na)*2*np.pi/na; cs,sn=np.cos(a_),np.sin(a_); w_=(np.abs(cs)**2.6+np.abs(sn)**2.6)**(-1/2.6)
    ring.append((np.stack([cs*w_*x1,np.full(na,y_),zc+sn*w_*rz],1),np.stack([cs,0*cs,sn],1)))
for h_ in range(len(ring)-1):
    for a_ in range(na):
        b_=(a_+1)%na; i0=len(patchV)
        for (x_,y_) in ((h_,a_),(h_,b_),(h_+1,b_),(h_+1,a_)): patchV.append(ring[x_][0][y_]); patchN.append(ring[x_][1][y_]); patchU.append(uc)
        patchF+=[[i0,i0+1,i0+2],[i0,i0+2,i0+3]]
patchV=np.array(patchV);patchF=np.array(patchF); print('patch verts',len(patchV),'cloth lining',len(patchV)-nskin)
if len(patchF):   # face outward
    fn=np.cross(patchV[patchF[0,1]]-patchV[patchF[0,0]],patchV[patchF[0,2]]-patchV[patchF[0,0]]); fn=np.cross(patchV[patchF[:,1]]-patchV[patchF[:,0]],patchV[patchF[:,2]]-patchV[patchF[:,0]]); w_=(fn*np.array(patchN)[patchF[:,0]]).sum(1)<0; patchF[w_]=patchF[w_][:,::-1]; print('winding fixed',int(w_.sum()))
# ---------------------------------------------------------------- webs between arm and trunk: hide triangles that a raised arm rips apart
kids={n:[] for n in nm}; par={}
for n in nm:
    for c_ in j['nodes'][by[n]].get('children',[]):
        q_=j['nodes'][c_].get('name'); 
        if q_ in kids: kids[n].append(q_); par[q_]=n
def fk(seq):
    M={n:np.eye(4) for n in nm}
    for b_,ax,dg_ in seq:
        o=(M[b_]@np.append(J[b_],1))[:3]; a_=np.array(ax,float); a_/=np.linalg.norm(a_); th_=np.radians(dg_); k_=np.array([[0,-a_[2],a_[1]],[a_[2],0,-a_[0]],[-a_[1],a_[0],0]]); r_=np.eye(3)+np.sin(th_)*k_+(1-np.cos(th_))*k_@k_; T=np.eye(4); T[:3,:3]=r_; T[:3,3]=o-r_@o; st_=[b_]
        while st_: q_=st_.pop(); M[q_]=T@M[q_]; st_+=kids[q_]
    return np.stack([M[n] for n in nm])
kk,qq=top4(full); region=((abs(P[:,0])>.12)&(P[:,1]>.95)&(P[:,1]<1.40))[t].all(1)
for seq in ([('clavicle_l',(0,0,1),20),('clavicle_r',(0,0,1),-20),('upperarm_l',(0,0,1),110),('upperarm_r',(0,0,1),-110)],[('upperarm_l',(1,0,0),-100),('upperarm_r',(1,0,0),-100)],[('upperarm_l',(1,0,0),60),('upperarm_r',(1,0,0),60)]):
    p_=lbs(P,kk,qq,fk(seq)); st_=np.max([np.linalg.norm(p_[t[:,i]]-p_[t[:,(i+1)%3]],axis=1)/np.maximum(np.linalg.norm(P[t[:,i]]-P[t[:,(i+1)%3]],axis=1),.002) for i in range(3)],0); m=region&(st_>3.2); drop|=m; print('web triangles',int(m.sum()))
# loose shards left in the arm and armpit region
_,iw=np.unique(np.round(Pn*700).astype(int),axis=0,return_inverse=True); iw=iw.ravel(); fw=iw[t[~drop]]; cc=comps(iw.max()+1,edges(fw)); tc2=cc[iw[t[:,0]]]; cn=np.bincount(tc2[~drop],minlength=iw.max()+1); m=region&~drop&(cn[tc2]<60)&(abs(P[t].mean(1)[:,0])>.15); drop|=m; print('loose shards hidden',int(m.sum()))
# ---------------------------------------------------------------- write
def add(arr,kind,target=None,mm=False):
    while len(g.bin)%4: g.bin.append(0)
    arr=np.ascontiguousarray(arr); o=len(g.bin); g.bin.extend(arr.tobytes()); b=dict(buffer=0,byteOffset=o,byteLength=arr.nbytes)
    if target: b['target']=target
    j['bufferViews'].append(b); a=dict(bufferView=len(j['bufferViews'])-1,componentType={'f':5126,'u':5125}.get(arr.dtype.kind) if arr.dtype!=np.uint8 else 5121,count=len(arr),type=kind)
    if mm: a['min']=np.atleast_1d(arr.min(0)).astype(float).tolist(); a['max']=np.atleast_1d(arr.max(0)).astype(float).tolist()
    j['accessors'].append(a); return len(j['accessors'])-1
Jw,Ww=g.view(at['JOINTS_0'])[0],g.view(at['WEIGHTS_0'])[0]; kk,qq=top4(full); Jw[:]=kk; Ww[:]=qq; ix=g.view(pr['indices'])[0].reshape(-1,3); ix[drop]=ix[drop][:,:1]; print('torn triangles hidden',int(drop.sum()))
if '--noshoulder' not in sys.argv:
    g.view(at['POSITION'])[0][:]=Pn; g.view(at['NORMAL'])[0][:]=Nn; ac=j['accessors'][at['POSITION']]; ac['min']=Pn.astype(np.float32).min(0).tolist(); ac['max']=Pn.astype(np.float32).max(0).tolist()
    pw,_=sample(patchV); pf=np.zeros((len(patchV),len(nm))); 
    for k,b in enumerate(B): pf[:,ji[b]]=pw[:,k]
    share(patchV,pf,np.arange(len(patchV))<nskin); a,b=top4(pf); mesh=next(m for m in j['meshes'] if m['name']=='SuperHero_Male')
    mesh['primitives'].append(dict(attributes=dict(POSITION=add(patchV.astype(np.float32),'VEC3',34962,True),NORMAL=add(np.array(patchN,np.float32),'VEC3',34962),TEXCOORD_0=add(np.array(patchU,np.float32),'VEC2',34962),JOINTS_0=add(a.astype(np.uint8),'VEC4',34962),WEIGHTS_0=add(b,'VEC4',34962)),indices=add(patchF.astype(np.uint32).reshape(-1,1),'SCALAR',34963),material=pr['material']))
# ---------------------------------------------------------------- finger and toe tracks
def R(ax,deg):
    ax=np.array(ax,float)/np.linalg.norm(ax); a=np.radians(deg); k=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+np.sin(a)*k+(1-np.cos(a))*k@k
def about(p,r): m=np.eye(4); m[:3,:3]=r; m[:3,3]=p-r@p; return m
def quat(m):
    q=np.array([m[2,1]-m[1,2],m[0,2]-m[2,0],m[1,0]-m[0,1]]); w_=np.sqrt(max(0,1+np.trace(m)))/2
    if w_>1e-3: return np.array([*(q/(4*w_)),w_])
    e_,vec=np.linalg.eigh(np.array([[m[0,0]-m[1,1]-m[2,2],m[0,1]+m[1,0],m[0,2]+m[2,0],m[2,1]-m[1,2]],[m[0,1]+m[1,0],m[1,1]-m[0,0]-m[2,2],m[1,2]+m[2,1],m[0,2]-m[2,0]],[m[0,2]+m[2,0],m[1,2]+m[2,1],m[2,2]-m[0,0]-m[1,1],m[1,0]-m[0,1]],[m[2,1]-m[1,2],m[0,2]-m[2,0],m[1,0]-m[0,1],np.trace(m)]])); return vec[:,-1]
def digits(s,curl,thumb):
    sg=1 if s=='_l' else -1; o={}
    for f in K:
        k=knuckles(f,s); T=np.eye(4); prev=GR['hand'+s]
        for i in range(3): 
            r=R((0,0,1),-sg*curl[i]) if f!='thumb' else R((1,.35*sg,0),thumb*(.5,.9,.8)[i]); T=T@about(k[i],r); G_=T@GR['%s_0%d%s'%(f,i+1,s)]; o['%s_0%d%s'%(f,i+1,s)]=np.linalg.inv(prev)@G_; prev=G_
    return o
CURL={'Sprint_Loop':((38,42,26),16),'Jog_Fwd_Loop':((28,30,18),12),'Roll':((30,30,18),12),'Push_Loop':((-30,-18,-8),-6),'Death01':((-6,-4,0),0),'Dance_Loop':((-10,-6,0),0),'Hit_Chest':((20,20,12),8)}
changed=0
for an in j['animations']:
    cu,tb=CURL.get(an['name'],((6,8,5),4)); dg_={**digits('_l',cu,tb),**digits('_r',cu,tb)}; T1=add(np.zeros((1,1),np.float32),'SCALAR',mm=True); ss=an['samplers']
    toe={}
    for c in an['channels']:
        n=j['nodes'][c['target']['node']]['name']
        if n in('ball_l','ball_r') and c['target']['path']=='rotation': toe[n]=c
    for n,c in toe.items():
        s=n[-2:]; tm=g.get(ss[c['sampler']]['input'])[:,0]; out=[]
        for ov in g.clip(an['name'],tm):
            Wp=g.world(ov); F_=Wp[by['foot'+s]]@np.linalg.inv(GR['foot'+s]); fwd=F_[:3,:3]@np.array((0,0,1.)); bh=(F_@np.append(J['ball'+s],1))[1]; up=np.degrees(np.arcsin(np.clip(-fwd[1],-1,1))); bend=np.clip(up,0,48)*(1-sm(bh,.10,.24)); out.append(quat((np.linalg.inv(GR['foot'+s])@about(J['ball'+s],R((1,0,0),-bend))@GR['ball'+s])[:3,:3]))
        out=np.array(out,np.float32); 
        for i in range(1,len(out)): out[i]*=1 if out[i]@out[i-1]>=0 else -1
        ss.append(dict(input=ss[c['sampler']]['input'],output=add(out,'VEC4'),interpolation='LINEAR')); c['sampler']=len(ss)-1; changed+=1
    for c in an['channels']:
        n=j['nodes'][c['target']['node']]['name']; p=c['target']['path']
        if n in dg_ and p in('rotation','translation'):
            m=dg_[n]; val=quat(m[:3,:3]) if p=='rotation' else m[:3,3]; ss.append(dict(input=T1,output=add(val.astype(np.float32)[None],'VEC4' if p=='rotation' else 'VEC3'),interpolation='LINEAR')); c['sampler']=len(ss)-1; changed+=1
print('tracks rewritten',changed)
json.dump({'knuckles':K},open('digits.json','w'))
while len(g.bin)%4: g.bin.append(0)
j['buffers'][0]['byteLength']=len(g.bin); js=json.dumps(j,ensure_ascii=False,separators=(',',':')).encode(); js+=b' '*(-len(js)%4); tot=12+8+len(js)+8+len(g.bin)
open(dst,'wb').write(struct.pack('<III',0x46546C67,2,tot)+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(g.bin),0x004E4942)+bytes(g.bin)); print('wrote',dst,tot)
