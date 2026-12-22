import bpy,sys,os,numpy as np,gzip,glob
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def human(**k):
    m=TargetService.get_default_macro_info_dict(); m.update({"gender":1.0,"age":.47,"muscle":.8,"weight":.42,"proportions":.8,"height":.55,"race":{"asian":.2,"african":.3,"caucasian":.5}}); m.update(k)
    h=HumanService.create_human(macro_detail_dict=m,scale=0.1,mask_helpers=False,detailed_helpers=False,extra_vertex_groups=False); TargetService.bake_targets(h)
    c=np.empty(len(h.data.vertices)*3); h.data.vertices.foreach_get('co',c); return h,c.reshape(-1,3)
out={}
h,c=human(); out['base']=c
for n,k in (('muscle',dict(muscle=1.0)),('lean',dict(weight=.3)),('young',dict(age=.40)),('prop',dict(proportions=1.0))): out['m_'+n]=human(**k)[1]-c
me=h.data; g=h.vertex_groups['body'].index if 'body' in h.vertex_groups else None
print('GROUPS',[v.name for v in h.vertex_groups][:60],len(c))
out['isbody']=np.array([any(x.group==g for x in v.groups) for v in me.vertices])
gr={v.index:v.name for v in h.vertex_groups}
for nm in gr.values():
    if any(s in nm for s in('eye','helper','joint','teeth','tongue')): pass
out['faces']=np.array([list(p.vertices)+([-1] if len(p.vertices)==3 else []) for p in me.polygons])
uv=me.uv_layers[0].data; out['uv']=np.array([[list(uv[l].uv) for l in p.loop_indices]+([[0,0]] if len(p.vertices)==3 else []) for p in me.polygons])
for nm in ('helper-l-eye','helper-r-eye'):
    if nm in h.vertex_groups: i=h.vertex_groups[nm].index; out[nm]=np.array([v.index for v in me.vertices if any(x.group==i for x in v.groups)])
td=LocationService.get_mpfb_data("targets")
for d in ('head','forehead','eyebrows','eyes','nose','mouth','chin','cheek','ears','neck','torso','arms','legs','hip','stomach','pelvis','feet','hands','buttocks'):
    for f in glob.glob(os.path.join(td,d,'*.target.gz')):
        a=[l.split() for l in gzip.open(f,'rt') if l.strip() and l[0]!='#']; 
        if not a: continue
        i=np.array([int(x[0]) for x in a]);v=np.array([[float(t) for t in x[1:4]] for x in a])*.1; D=np.zeros_like(c,dtype=np.float32); D[i]=np.stack([v[:,0],-v[:,2],v[:,1]],1); out['t_'+os.path.basename(f)[:-10]]=D
np.savez_compressed('base.npz',**out); print('OK',len(out),c.min(0),c.max(0))
