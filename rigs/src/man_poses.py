import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from lab import *
X=(1,0,0);Y=(0,1,0);Z=(0,0,1)
def ch(a,bs,ax,d): [rot(a,b,ax,d/len(bs)) for b in bs]
SP=('spine_01','spine_02','spine_03'); NK=('neck_01','Head')
# +X rotation tips the body forward and swings a hanging limb backward
def sprint(a):
    rot(a,'pelvis',X,12); ch(a,SP,X,10); ch(a,NK,X,-16); ch(a,SP,Y,18); rot(a,'thigh_l',X,-88); rot(a,'calf_l',X,95); rot(a,'foot_l',X,-8); rot(a,'thigh_r',X,26); rot(a,'calf_r',X,28); rot(a,'foot_r',X,32); rot(a,'ball_r',X,-38)
    rot(a,'upperarm_r',X,-58); rot(a,'lowerarm_r',X,-92); rot(a,'upperarm_l',X,62); rot(a,'lowerarm_l',X,-88)
def dodge(a):
    rot(a,'pelvis',Z,-14); ch(a,SP,Z,-26); ch(a,SP,Y,-32); ch(a,SP,X,16); ch(a,NK,Z,18); rot(a,'thigh_l',Z,42); rot(a,'thigh_l',X,-34); rot(a,'calf_l',X,58); rot(a,'thigh_r',Z,-20); rot(a,'thigh_r',X,-48); rot(a,'calf_r',X,86); rot(a,'foot_l',X,-14); rot(a,'foot_r',X,-30)
    rot(a,'upperarm_l',Z,72); rot(a,'lowerarm_l',Y,-40); rot(a,'upperarm_r',Z,-48); rot(a,'lowerarm_r',X,-70)
def fall(a):
    rot(a,'pelvis',X,-62); ch(a,SP,X,28); ch(a,NK,X,34); rot(a,'thigh_l',X,-52); rot(a,'calf_l',X,72); rot(a,'thigh_r',X,-20); rot(a,'calf_r',X,34); rot(a,'thigh_r',Z,-16); rot(a,'upperarm_l',X,55); rot(a,'upperarm_l',Z,34); rot(a,'lowerarm_l',X,-22); rot(a,'upperarm_r',X,62); rot(a,'upperarm_r',Z,-40); rot(a,'lowerarm_r',X,-30)
def grip(a):
    rot(a,'pelvis',X,24); ch(a,SP,X,30); ch(a,NK,X,-34); ch(a,SP,Y,12); rot(a,'thigh_l',X,-58); rot(a,'calf_l',X,60); rot(a,'thigh_r',X,14); rot(a,'calf_r',X,26); rot(a,'foot_r',X,22); rot(a,'ball_r',X,-30)
    for s,g in (('_l',1),('_r',-1)): rot(a,'clavicle'+s,Z,g*12); rot(a,'upperarm'+s,X,-118); rot(a,'upperarm'+s,Y,-g*22); rot(a,'lowerarm'+s,X,-38); rot(a,'lowerarm'+s,Y,-g*18); rot(a,'hand'+s,X,42)
def reach(a):
    for s,g in (('_l',1),('_r',-1)): rot(a,'clavicle'+s,Z,g*22); rot(a,'upperarm'+s,Z,g*128); rot(a,'lowerarm'+s,Z,g*22)
    ch(a,SP,X,-22); ch(a,NK,X,-26)
def squat(a):
    for s,g in (('_l',1),('_r',-1)): rot(a,'thigh'+s,Z,g*14); rot(a,'thigh'+s,X,-98); rot(a,'calf'+s,X,122); rot(a,'foot'+s,X,-24); rot(a,'upperarm'+s,X,-60); rot(a,'lowerarm'+s,X,-110)
    ch(a,SP,X,30)
POSES=dict(sprint=sprint,dodge=dodge,fall=fall,grip=grip,reach=reach,squat=squat)
if __name__=='__main__':
    src,out,tag=sys.argv[sys.argv.index('--')+1:][:3]; arm=load(src); body=bpy.data.objects['SuperHero_Male']; ico=bpy.data.objects.get('Icosphere'); 
    if ico: bpy.data.objects.remove(ico)
    rest=coords(body);T=tris(body); A0=np.linalg.norm(np.cross(rest[T[:,1]]-rest[T[:,0]],rest[T[:,2]]-rest[T[:,0]]),axis=1); big=A0>1.5e-6; cam=setup_render(760,900); bpy.context.scene.display.shading.color_type='TEXTURE'; tot=0
    _,inv=np.unique(np.round(rest*400).astype(np.int64),axis=0,return_inverse=True); inv=inv.ravel(); cnt=np.bincount(inv)
    for nm,f in POSES.items():
        reset(arm); f(arm); p=coords(body); a,mx,mn=quality(rest,p,T); b=big&((a<.2)|(mx>2.4)); tot+=b.sum()
        m=np.stack([np.bincount(inv,p[:,i])/cnt for i in range(3)],1); m0=np.stack([np.bincount(inv,rest[:,i])/cnt for i in range(3)],1); gap=np.linalg.norm(p-m[inv],axis=1)-np.linalg.norm(rest-m0[inv],axis=1)
        print('%-7s bad=%4d p99.9 stretch %.2f  widest crack %.1f mm, cracks>4mm %d'%(nm,b.sum(),np.percentile(mx[big],99.9),gap.max()*1000,(gap>.004).sum()))
        c0=(p.min(0)+p.max(0))/2; sz=max(p[:,1].max()-p[:,1].min(),(max(np.ptp(p[:,2]),np.ptp(p[:,0]))*1.1))*1.1; shot(cam,'%s/%s_%s.png'%(out,tag,nm),(1,.15,.75) if nm!='reach' else (.2,.1,1),tuple(c0),sz)
    print('TOTAL',tot)
