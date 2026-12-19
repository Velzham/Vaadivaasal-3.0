"""RTMPose AP-10K analysis of one reference clip. Uses the installed VelzhamAI motion runtime only.
Run: /Volumes/ViKiSSD/VelzhamAI/runtimes/motion/venv311/bin/python tools/motion/ref_pose.py CLIP.mp4 OUTDIR x0 y0 x1 y1
No detector is installed: the first box is given; every later box comes from the previous frame's keypoints.
Outputs: annotated.mp4, keypoints.json (raw and smoothed), joints.csv (angles, contacts), manifest.json."""
import sys, json, hashlib, os, math
import numpy as np, cv2
from rtmlib.tools.pose_estimation.rtmpose import RTMPose

MODEL = "/Volumes/ViKiSSD/VelzhamAI/models/motion/rtmpose-ap10k/20230831/rtmpose_onnx/rtmpose-m_simcc-ap10k_pt-aic-coco_210e-256x256-7a041aa1_20230206/end2end.onnx"
NAMES = ["L_eye","R_eye","nose","neck","tail_root","L_shoulder","L_elbow","L_fpaw","R_shoulder","R_elbow","R_fpaw",
         "L_hip","L_knee","L_bpaw","R_hip","R_knee","R_bpaw"]
BONES = [(0,2),(1,2),(2,3),(3,4),(3,5),(5,6),(6,7),(3,8),(8,9),(9,10),(4,11),(11,12),(12,13),(4,14),(14,15),(15,16)]
LIMBS = {"LF":(5,6,7),"RF":(8,9,10),"LH":(11,12,13),"RH":(14,15,16)}
CONF = 0.5   # below this a joint is flagged, never used
COL = {"L":(60,220,60),"R":(40,140,255),"C":(255,255,255)}

def angle(a,b,c):
    v1,v2=a-b,c-b
    return math.degrees(math.acos(np.clip(np.dot(v1,v2)/(np.linalg.norm(v1)*np.linalg.norm(v2)+1e-9),-1,1)))

def main():
    src,out=sys.argv[1],sys.argv[2]
    box=np.array([float(v) for v in sys.argv[3:7]])
    os.makedirs(out,exist_ok=True)
    pose=RTMPose(MODEL,model_input_size=(256,256),backend="onnxruntime",device="cpu")
    cap=cv2.VideoCapture(src)
    fps=cap.get(cv2.CAP_PROP_FPS)
    frames,kp,sc,boxes,held_flags=[],[],[],[],[]
    while True:
        ok,img=cap.read()
        if not ok:break
        k,s=pose(img,[box.tolist()])
        k,s=k[0],s[0]
        frames.append(img);kp.append(k);sc.append(s);boxes.append(box.copy())
        good=k[s>=CONF]
        held=1
        if len(good)>=8:
            lo,hi=good.min(0),good.max(0)
            c=(lo+hi)/2;wh=np.maximum(hi-lo,[200,150])*1.15   # padding on top of RTMPose's own 1.25
            nb=np.r_[c-wh/2,c+wh/2]
            oc=(box[:2]+box[2:])/2
            if np.linalg.norm(c-oc)<0.3*(box[2]-box[0]):   # a jump this large is drift, not motion
                box=0.6*nb+0.4*box
                held=0
        held_flags.append(held)
    kp=np.array(kp);sc=np.array(sc)
    # Flag: low score, or far from the 5-frame median of its own track (a jump to the wrong limb).
    body0=np.median(np.linalg.norm(kp[:,3]-kp[:,4],axis=1))
    flag=sc<CONF
    for i in range(len(kp)):
        lo,hi=max(0,i-2),min(len(kp),i+3)
        med=np.median(kp[lo:hi],axis=0)
        flag[i]|=np.linalg.norm(kp[i]-med,axis=1)>0.15*body0
    # Smooth with a centred 5-tap kernel over reliable samples only. No reliable neighbour: NaN.
    sm=np.full_like(kp,np.nan)
    w=np.array([1,2,3,2,1],float)
    for i in range(len(kp)):
        lo,hi=max(0,i-2),min(len(kp),i+3)
        ww=w[2-(i-lo):2+(hi-i)][:,None]*(~flag[lo:hi])
        tot=ww.sum(0)
        ok=(tot>0)&(~flag[i])
        sm[i,ok]=((kp[lo:hi]*ww[:,:,None]).sum(0)/np.maximum(tot,1e-9)[:,None])[ok]
    # Joint data. Image y grows down. Body length = neck to tail root, for scale-free measures.
    rows=[]
    ground=np.nanpercentile(sm[:,[7,10,13,16],1],95,axis=0)
    for i,p in enumerate(sm):
        body=np.linalg.norm(p[3]-p[4])+1e-6
        r={"frame":i,"t":round(i/fps,4),"body_px":round(body,1),
           "trunk_pitch_deg":round(math.degrees(math.atan2(-(p[3,1]-p[4,1]),abs(p[3,0]-p[4,0]))),2),
           "neck_drop":round((p[2,1]-p[3,1])/body,3)}
        for n,(a,b,c) in LIMBS.items():
            r[n+"_angle"]=round(angle(p[a],p[b],p[c]),1)
            top=p[a];paw=p[c]
            d=1 if sm[-1,4,0]<sm[-1,3,0] else -1   # travel direction along x
            r[n+"_reach"]=round(d*(paw[0]-top[0])/body,3)       # + paw ahead of its girdle
            r[n+"_lift"]=round((ground[list(LIMBS).index(n)]-paw[1])/body,3)
            r[n+"_conf"]=round(float(sc[i,[a,b,c]].min()),2)
        rows.append(r)
    # Contact without a fixed camera: in stance the hoof travels backward relative to its girdle
    # while the leg is near full extension. Swing moves it forward or shortens the leg.
    for n,(a,b,c) in LIMBS.items():
        ext=np.array([(sm[i,c,1]-sm[i,a,1])/rows[i]["body_px"] for i in range(len(rows))])
        reach=np.array([rows[i][n+"_reach"] for i in range(len(rows))])
        for i,r in enumerate(rows):
            dr=(reach[min(i+1,len(rows)-1)]-reach[max(i-1,0)])/2
            r[n+"_ext"]=round(float(ext[i]/np.nanmax(ext)),3)
            r[n+"_stance"]=int(dr<0.0 and ext[i]>0.88*np.nanmax(ext))
    with open(os.path.join(out,"joints.csv"),"w") as f:
        keys=list(rows[0].keys());f.write(",".join(keys)+"\n")
        for r in rows:f.write(",".join(str(r.get(k,"")) for k in keys)+"\n")
    json.dump({"names":NAMES,"fps":fps,"conf_threshold":CONF,"raw":kp.round(2).tolist(),"smooth":[[None if np.isnan(v[0]) else [round(float(v[0]),2),round(float(v[1]),2)] for v in f] for f in sm],"flagged":flag.astype(int).tolist(),"box_held":held_flags,
               "scores":sc.round(3).tolist(),"boxes":np.array(boxes).round(1).tolist()},open(os.path.join(out,"keypoints.json"),"w"))
    # Annotated footage, native size, same frame count and rate.
    h,wd=frames[0].shape[:2]
    vw=cv2.VideoWriter(os.path.join(out,"annotated.mp4"),cv2.VideoWriter_fourcc(*"mp4v"),fps,(wd,h))
    for i,img in enumerate(frames):
        im=img.copy();p=sm[i];s=sc[i]
        for a,b in BONES:
            if flag[i,a] or flag[i,b]:continue
            side=NAMES[b][0] if NAMES[b][0] in "LR" else "C"
            cv2.line(im,tuple(p[a].astype(int)),tuple(p[b].astype(int)),COL[side],3,cv2.LINE_AA)
        for j in range(17):
            if flag[i,j]:
                q=tuple(kp[i,j].astype(int));cv2.circle(im,q,9,(0,0,255),2,cv2.LINE_AA)
                cv2.putText(im,"?",(q[0]+10,q[1]-6),cv2.FONT_HERSHEY_SIMPLEX,0.8,(0,0,255),2);continue
            c=(0,0,255) if j in (7,10,13,16) and rows[i].get({7:"LF",10:"RF",13:"LH",16:"RH"}[j]+"_stance") else (255,255,255)
            cv2.circle(im,tuple(p[j].astype(int)),6,c,-1,cv2.LINE_AA)
        x0,y0,x1,y1=boxes[i].astype(int);cv2.rectangle(im,(x0,y0),(x1,y1),(200,200,200),1)
        txt=f"f{i}  stance "+" ".join(n for n in LIMBS if rows[i][n+'_stance'])
        cv2.putText(im,txt,(30,60),cv2.FONT_HERSHEY_SIMPLEX,1.4,(255,255,255),3,cv2.LINE_AA)
        vw.write(im)
    vw.release()
    json.dump({"source":src,"source_sha256":hashlib.sha256(open(src,"rb").read()).hexdigest(),"model":MODEL,
               "model_sha256":hashlib.sha256(open(MODEL,"rb").read()).hexdigest(),"frames":len(frames),"fps":fps,
               "seed_box":sys.argv[3:7],"mean_score":float(sc.mean()),
               "flagged_points":int(flag.sum()),"flagged_by_joint":dict(zip(NAMES,flag.sum(0).astype(int).tolist())),"box_held_frames":int(sum(held_flags))},open(os.path.join(out,"manifest.json"),"w"),indent=2)
    print("frames",len(frames),"mean score",round(float(sc.mean()),3),"flagged",int(flag.sum()),dict(zip(NAMES,flag.sum(0).tolist())))

main()
