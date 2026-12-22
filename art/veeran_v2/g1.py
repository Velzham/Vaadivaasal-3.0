from gr import *
# usage: g1.py NAME SEED view view ...
name,seed,views=sys.argv[1],int(sys.argv[2]),sys.argv[3:]
s=S('trellis-community-trellis'); R='/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0/art/veeran_v2/refs/'
s.call('start_session',[]); multi=len(views)>1
s.call('lambda_1' if multi else 'lambda',[])
if multi:
    fs=[{'image':s.up(R+v+'.png'),'caption':None} for v in views]; g=s.call('preprocess_images',[fs])['data'][0]; im=None
    for i,x in enumerate(find(g)): urllib.request.urlretrieve(x['url'],f'pre_{name}_{i}.png')
else: im=s.call('preprocess_image',[s.up(R+views[0]+'.png')])['data'][0]; g=[]
o=s.call('generate_and_extract_glb',[im,g,None,seed,7.5,25,3.0,25,'stochastic',.9,2048],wait=600)
if o:
    for x in find(o['data']):
        e=x['path'].rsplit('.',1)[-1]; f=f'gen_{name}.{e}'
        if not os.path.exists(f): urllib.request.urlretrieve(x['url'],f); print('saved',f,os.path.getsize(f))
