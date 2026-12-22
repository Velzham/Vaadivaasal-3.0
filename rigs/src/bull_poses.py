import sys,os; sys.path.insert(0,os.path.dirname(__file__)); from lab import *
X=(1,0,0);Y=(0,1,0);Z=(0,0,1)
def leg_f(a,s,scap,hum,rad,can,pas=0,hoof=0):
    for b,d in zip(('scap','hum','rad','can','pas','hoof'),(scap,hum,rad,can,pas,hoof)): rot(a,'f%s_%s'%(s,b),X,d)
def leg_h(a,s,fem,tib,mt,pas=0,hoof=0):
    for b,d in zip(('fem','tib','mt','pas','hoof'),(fem,tib,mt,pas,hoof)): rot(a,'h%s_%s'%(s,b),X,d)
def spine(a,d,axis=X):
    for b in ('spine1','spine1b','spine2','spine2b','chest','chestb'): rot(a,b,axis,d/6)
def tail(a,d,axis=X):
    for i in range(1,7): rot(a,'tail%d'%i,axis,d/6)
def neck(a,p,y=0,r=0):
    for b,s in (('neck1',.4),('neck2',.33),('head',.27)): rot(a,b,Y,y*s); rot(a,b,X,p*s); rot(a,b,Z,r*s)
def gallop_out(a):
    spine(a,-10); neck(a,10); tail(a,-70)
    leg_f(a,'N',-12,-38,6,2,-10); leg_f(a,'F',-8,-28,2,18,10)
    leg_h(a,'N',42,-12,8,35,20); leg_h(a,'F',34,-8,10,30,10)
def gallop_in(a):
    spine(a,16); neck(a,-6); tail(a,-60)
    leg_f(a,'N',8,10,-35,105,50,20); leg_f(a,'F',10,22,-10,70,40,15)
    leg_h(a,'N',-48,40,-22,20,10); leg_h(a,'F',-38,34,-22,25,10)
def rear(a):
    rot(a,'com',X,-42); neck(a,34); tail(a,20)
    leg_h(a,'N',14,34,-6,0,0); leg_h(a,'F',22,24,-4,0,0)
    leg_f(a,'N',-6,-18,-20,95,40,20); leg_f(a,'F',-4,-10,-14,75,35,15)
def kick(a):
    rot(a,'com',X,16); neck(a,-24); tail(a,-80)
    leg_h(a,'N',72,-38,34,30,20); leg_h(a,'F',60,-30,30,25,15)
    leg_f(a,'N',-4,-22,6,0,0); leg_f(a,'F',-2,-18,4,0,0)
def hook(a):
    spine(a,14,Y); neck(a,52); neck(a,-8,48,32); tail(a,25,Z)
    leg_f(a,'N',-6,-20,4,0); leg_f(a,'F',6,8,4,0); leg_h(a,'N',10,0,0); leg_h(a,'F',-8,4,0)
    rot(a,'dew1',Z,16); rot(a,'dew2',Z,14)
def toss(a):
    neck(a,-55); spine(a,-8); rot(a,'dew1',X,-12)
def follow(a):
    rot(a,'hump',Z,20); rot(a,'dew1',Z,25); rot(a,'dew2',Z,22); rot(a,'dew3',Z,15); tail(a,100,Z)
    for e,s in (('ear_L',1),('ear_R',-1)): rot(a,e,Y,45*s); rot(a,e,Z,-25*s)
POSES=dict(gallop_out=gallop_out,gallop_in=gallop_in,rear=rear,kick=kick,hook=hook,toss=toss,follow=follow)
if __name__=='__main__':
    src,out,tag=sys.argv[sys.argv.index('--')+1:][:3]; heat=len(sys.argv)>sys.argv.index('--')+4
    arm=load(src); body=bpy.data.objects['Bull']
    for k in body.data.shape_keys.key_blocks: k.value=0
    ico=bpy.data.objects.get('Icosphere'); 
    if ico: bpy.data.objects.remove(ico)
    rest=coords(body);T=tris(body);names,W=weights(body,arm); dom=W.argmax(1)[T[:,0]]
    # ignore slivers: they carry no visual area
    A0=np.linalg.norm(np.cross(rest[T[:,1]]-rest[T[:,0]],rest[T[:,2]]-rest[T[:,0]]),axis=1); big=A0>np.percentile(A0,10)
    cam=setup_render(1000,760); tot=0
    for nm,f in POSES.items():
        reset(arm); f(arm); p=coords(body); a,mx,mn=quality(rest,p,T)
        bad=big&((a<.25)|(mx>2.2)); tot+=bad.sum()
        by={names[i]:int((bad&(dom==i)).sum()) for i in set(dom[bad])}
        top=sorted(by.items(),key=lambda x:-x[1])[:7]
        print('%-11s bad=%5d stretch>2.2=%5d collapse<.25=%5d  p99.5 stretch %.2f  %s'%(nm,bad.sum(),(big&(mx>2.2)).sum(),(big&(a<.25)).sum(),np.percentile(mx[big],99.5),top))
        s=np.ones(len(rest)); c=np.ones(len(rest)); np.maximum.at(s,T.ravel(),np.repeat(np.where(big,mx,1),3)); np.minimum.at(c,T.ravel(),np.repeat(np.where(big,a,1),3))
        r=np.clip((s-1.3)/1.2,0,1); b=np.clip((.6-c)/.4,0,1); base=.62
        colour(body,np.stack((base+(1-base)*r-.4*b,base-.5*r-.4*b,base-.5*r+(1-base)*b),1))
        c0=(p.min(0)+p.max(0))/2; sz=max(p[:,2].max()-p[:,2].min(),(p[:,1].max()-p[:,1].min())*1.32)*1.08
        shot(cam,'%s/%s_%s.png'%(out,tag,nm),(1,.12,.35),tuple(c0),sz)
    print('TOTAL bad',tot)
