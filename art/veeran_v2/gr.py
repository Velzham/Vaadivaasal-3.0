import urllib.request,json,sys,uuid,time,os
class S:
    def __init__(s,host): s.b=f'https://{host}.hf.space/gradio_api'; s.h=uuid.uuid4().hex[:11]; s.cfg=json.load(urllib.request.urlopen(f'https://{host}.hf.space/config',timeout=40))
    def up(s,p):
        assert os.path.dirname(os.path.abspath(p)).endswith('art/veeran_v2/refs')   # only the four approved files
        bd=uuid.uuid4().hex; data=open(p,'rb').read()
        body=(f'--{bd}\r\nContent-Disposition: form-data; name="files"; filename="{os.path.basename(p)}"\r\nContent-Type: image/png\r\n\r\n').encode()+data+f'\r\n--{bd}--\r\n'.encode()
        r=json.load(urllib.request.urlopen(urllib.request.Request(s.b+'/upload',body,{'Content-Type':f'multipart/form-data; boundary={bd}'}),timeout=90)); return {'path':r[0],'meta':{'_type':'gradio.FileData'},'orig_name':os.path.basename(p),'mime_type':'image/png'}
    def call(s,name,data,wait=420):
        d=next(d for d in s.cfg['dependencies'] if d.get('api_name')==name)
        # hidden inputs (state) are filled by the server: the queue takes the full list
        body={'data':data,'fn_index':d['id'],'session_hash':s.h,'trigger_id':None,'event_data':None}
        r=json.load(urllib.request.urlopen(urllib.request.Request(s.b+'/queue/join',json.dumps(body).encode(),{'Content-Type':'application/json'}),timeout=60))
        t=time.time(); st=urllib.request.urlopen(f'{s.b}/queue/data?session_hash={s.h}',timeout=wait)
        for l in st:
            if not l.startswith(b'data:'): continue
            m=json.loads(l[5:]); k=m.get('msg')
            if k in('estimation','process_starts','log'): print(int(time.time()-t),k,m.get('rank',''),str(m.get('log',''))[:200],flush=True)
            if k=='process_completed':
                print(int(time.time()-t),'done',m['success'],'' if m['success'] else json.dumps(m['output'])[:600],flush=True); return m['output'] if m['success'] else None
def find(o):
    if isinstance(o,dict):
        if o.get('path'): yield o
        else:
            for v in o.values(): yield from find(v)
    elif isinstance(o,list):
        for v in o: yield from find(v)
