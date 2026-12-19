extends "res://tests/round_catch.gd"
# Rendered performance baseline: the scripted catch round (approach, catch, six resistance moves) at the
# project resolution. Run with VV_NO_SAVE=1 VV_PROFILE=1 MODE=key godot --path . -s tests/perf_baseline.gd
# VSYNC=0 uncaps the frame rate to measure frame cost. VSYNC=1 checks for drops at the display rate.
var frames:PackedFloat32Array=[]
var t_wall:=0
var mon={"process_ms":0.0,"physics_ms":0.0,"draw_calls":0.0,"objects":0.0,"static_mb":0.0,"video_mb":0.0,"n":0}
var phases={}
var rcpu:=0.0
var rgpu:=0.0
var spikes:=[]

func _initialize():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if OS.get_environment("VSYNC")=="0" else DisplayServer.VSYNC_ENABLED)
	super._initialize()
	Engine.max_fps=0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)

func _process(dt):
	if n>30:
		frames.append(dt*1000.0)
		mon.process_ms+=Performance.get_monitor(Performance.TIME_PROCESS)*1000.0
		mon.physics_ms+=Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0
		mon.draw_calls+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		mon.objects=Performance.get_monitor(Performance.OBJECT_COUNT)
		mon.static_mb=maxf(mon.static_mb,Performance.get_monitor(Performance.MEMORY_STATIC_MAX)/1048576.0)
		mon.video_mb=maxf(mon.video_mb,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0)
		mon.n+=1
		var vp=root.get_viewport_rid()
		rcpu+=RenderingServer.viewport_get_measured_render_time_cpu(vp)+RenderingServer.get_frame_setup_time_cpu()
		rgpu+=RenderingServer.viewport_get_measured_render_time_gpu(vp)
		if dt*1000.0>20.0 and spikes.size()<30:
			spikes.append([n,snappedf(dt*1000.0,.1),a.brain.st if a.brain!=null else "-",a.caught])
		if a.brain!=null:
			var k="hump" if a.caught else "foot"
			phases[k]=phases.get(k,0)+1
	return super._process(dt)

func pct(arr:Array,p:float)->float:
	if arr.is_empty():return 0.0
	return arr[clampi(int(p*(arr.size()-1)),0,arr.size()-1)]

func _finalize():
	var s=Array(frames)
	s.sort()
	var total=0.0
	for f in s:total+=f
	var n_f=maxf(1,mon.n)
	var over=0
	for f in s:if f>1000.0/58.0:over+=1
	var r={"frames":s.size(),"fps_mean":1000.0*s.size()/maxf(total,1.0),"frame_ms_p50":pct(s,.5),"frame_ms_p95":pct(s,.95),
		"frame_ms_p99":pct(s,.99),"frame_ms_max":pct(s,1.0),"frames_over_17ms":over,"process_ms":mon.process_ms/n_f,
		"physics_ms":mon.physics_ms/n_f,"draw_calls":mon.draw_calls/n_f,"objects":mon.objects,"static_mb_max":mon.static_mb,
		"video_mb":mon.video_mb,"render_cpu_ms":rcpu/n_f,"render_gpu_ms":rgpu/n_f,"spikes":spikes,"phase_frames":phases,"sections":(load("res://bull_perf.gd").report() if ResourceLoader.exists("res://bull_perf.gd") else {})}
	var out=OS.get_environment("PERF_OUT")
	if out!="":
		var f=FileAccess.open(out,FileAccess.WRITE)
		f.store_string(JSON.stringify(r,"  "))
	print("PERF ",JSON.stringify(r))
