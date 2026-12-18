class_name BroadcastCam
extends RefCounted
# TV telecast camera. A fixed tower camera above the middle of the long rail pans, tilts and zooms its lens like a
# football or cricket broadcast. A low iso camera is cut to for impacts. The tower position is fixed, so
# screen up is always the same world direction. screen_to_world() maps keys and stick to it.
# Units: metres (arena px x 0.02), seconds. fov is horizontal degrees.
const TOWER=Vector3(16.0,11.5,8.5)   # south-east, on the open east end beside the south wall, looking west down the run
const FOV_WIDE=50.0
const FOV_MED=27.0
const FOV_TIGHT=15.0
const CUT_DIST=11.0       # iso camera distance from the action
const CUT_HEIGHT=3.4

var cam:Camera3D
var look=Vector3(0,.8,0)
var fov=FOV_WIDE
var punch=0.0            # extra zoom-in impulse, decays
var shake=0.0
var cut_t=0.0
var cut_pos=Vector3.ZERO
var cut_look=Vector3.ZERO
var cut_fov=34.0
var shot="wide"
var clock=0.0

static func forward2()->Vector2:
	return Vector2(-TOWER.x,-TOWER.z).normalized()

# Keys and stick are screen relative: up is away from the tower, right is to the viewer's right.
static func screen_to_world(m:Vector2)->Vector2:
	var f=forward2()
	return Vector2(-f.y,f.x)*m.x+f*(-m.y)

static func world_to_screen(v:Vector2)->Vector2:
	var f=forward2()
	return Vector2(v.dot(Vector2(-f.y,f.x)),-v.dot(f))

func _init(c:Camera3D):
	cam=c
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.near=.5
	cam.far=90.0
	cam.position=TOWER
	cam.fov=fov

# Cut to the low iso camera for a moment of impact.
func cut(b:Vector3,p:Vector3,hv:Vector3,secs:float):
	var c=(b+p)*.5
	var n=Vector3(-hv.z,0,hv.x)
	# Stay on the tower side (low rail) so the far crowd is the backdrop.
	var side=1.0 if n.z*signf(TOWER.z)>0.0 else -1.0
	if absf(n.z)<.35:side=1.0 if n.x*signf(TOWER.x)>0.0 else -1.0
	cut_pos=c+n*side*CUT_DIST+Vector3(0,CUT_HEIGHT,0)
	cut_pos.x=clampf(cut_pos.x,-14.0,14.0)
	cut_pos.z=clampf(cut_pos.z,-16.0,16.0)
	cut_look=c+hv*.5+Vector3(0,1.3,0)
	cut_fov=40.0
	cut_t=secs

func plan(s:Dictionary)->Dictionary:
	var b:Vector3=s.b
	var p:Vector3=s.p
	var hv:Vector3=s.hv
	var d=b.distance_to(p)
	var mid=(b+p)*.5+Vector3(0,.8,0)
	var out={"look":mid,"fov":FOV_WIDE,"rate":2.6,"zoom":1.8,"shot":"wide"}
	if not s.started:
		out.look=Vector3(-6.0,1.2,0)
		out.fov=FOV_WIDE+4.0
		return out
	if s.caught:
		# The hold: tight on the pair at hump height, with a slow breathing push.
		out.look=b+Vector3(0,1.2,0)+hv*.15
		out.fov=FOV_TIGHT+1.5*sin(clock*.9)
		out.rate=7.0
		out.zoom=3.0
		out.shot="hold"
		return out
	if s.air:
		out.look=p+Vector3(0,1.0+s.air,0)
		out.fov=FOV_MED-3.0
		out.rate=6.0
		out.zoom=3.0
		out.shot="air"
		return out
	match s.st:
		"emerge","brake":
			# Establish the entrance. The gate stays in frame as the bull bursts out.
			out.look=Vector3(b.x+2.5,1.3,b.z)
			out.fov=36.0
			out.rate=3.5
			out.shot="gate"
		"charge","escape":
			var lead=1.6+s.spd*.28
			out.look=b+hv*lead+Vector3(0,.9,0)
			if d<9.0:out.look=out.look.lerp(mid,.35)
			out.fov=lerpf(33.0,26.0,clampf(s.spd/8.0,0,1))
			out.rate=6.5
			out.zoom=2.4
			out.shot="track"
		"windup","display","intimidate","kick","circle","hook","toss","counter":
			out.look=b.lerp(p,.3 if d<7.0 else 0.0)+Vector3(0,.9,0)
			out.fov=FOV_MED-(4.0 if s.st in ["windup","hook","kick","toss"] else 0.0)
			out.rate=4.2
			out.zoom=2.6
			out.shot="close"
		"recover","pivot":
			out.look=mid
			out.fov=lerpf(FOV_MED,FOV_WIDE,clampf(d/12.0,0,1))
			out.rate=3.6
			out.shot="mid"
		_:
			out.fov=clampf(FOV_MED+d*1.3,FOV_MED+3.0,FOV_WIDE)
			out.rate=2.6
			out.shot="wide"
	return out

func update(dt:float,s:Dictionary):
	clock+=dt
	var pl=plan(s)
	shot=pl.shot
	look=look.lerp(pl.look,1.0-exp(-dt*pl.rate))
	var k=pl.zoom if pl.fov<fov else pl.zoom*.6
	fov=lerpf(fov,pl.fov,1.0-exp(-dt*k))
	punch=lerpf(punch,0.0,1.0-exp(-dt*5.5))
	var jitter=Vector3(sin(clock*91.0),cos(clock*77.0),0)*shake*.012
	if cut_t>0.0:
		cut_t-=dt
		cam.position=cut_pos
		cam.look_at(cut_look)
		cam.fov=cut_fov-punch*.5
		shot="iso"
	else:
		cam.position=TOWER
		cam.look_at(look)
		cam.fov=maxf(8.0,fov-punch)
	cam.rotate_object_local(Vector3.RIGHT,jitter.y)
	cam.rotate_object_local(Vector3.UP,jitter.x)
