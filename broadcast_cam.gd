class_name BroadcastCam
extends RefCounted
# TV telecast camera (north star 10, Vi 21 Dec 2026). The tower sits DIRECTLY
# STRAIGHT on the Vaadivaasal lane axis (z=0) beyond the exit, high like a
# sports telecast, looking west down the wide straight lane to the gate and
# gopuram. The bull runs gate -> exit, toward the camera end. Default shot is
# the wide telecast; the lens zooms in ONLY on action (catch/hold, hit, toss)
# and returns to wide. A low iso camera is cut to for impacts. The tower
# position is fixed, so screen up is always toward the gate.
# Units: metres (arena px x 0.02), seconds. fov is horizontal degrees.
const TOWER=Vector3(23.5,9.5,0.0)   # on the lane axis beyond the exit, straight down the run
const FOV_WIDE=58.0
const FOV_MED=30.0
const FOV_TIGHT=16.0
# The hold, when the bull stands between the tower and the player: a crane shot
# over the bull's back. It stays on the tower side, so the lean keys stay true.
const CRANE=Vector3(2.6,6.4,0.0)
const CRANE_FOV=40.0
const CUT_DIST=11.0       # iso camera distance from the action
const CUT_HEIGHT=4.2

# The struggle: one steady boom on the tower side, so the stick stays true. It is late when he bursts and it takes the blows.
const BOOM=Vector3(7.6,7.4,0.0)
const BOOM_FOV=42.0
var wide=1.0
var boom=0.0               # 0 tower, 1 boom
var boom_at=Vector3.ZERO
var boom_v=Vector3.ZERO
var blow=Vector3.ZERO      # m, spring
var blow_v=Vector3.ZERO
var blow_scale=1.0

func hit(dir:Vector3,power:float):
	blow_v+=dir.normalized()*power

func settle(at:Vector3):
	boom=1.0
	wide=1.0
	boom_at=at
	boom_v=Vector3.ZERO
	blow=Vector3.ZERO
	blow_v=Vector3.ZERO

func ride(dt:float,s:Dictionary):
	var on:bool=s.get("struggle",false)
	# Thrown clear: the picture stays on him and opens until both fit.
	var apart:float=s.b.distance_to(s.p)
	var goal:Vector3=s.b.lerp(s.p,lerpf(.45,.62,clampf(apart*.5,0,1)))+Vector3.UP*.75
	wide=lerpf(wide,1.0+clampf(apart-1.5,0.0,5.0)*.13,1.0-exp(-dt*3.5))
	if on and boom<=0.0:
		boom_at=goal
		boom_v=Vector3.ZERO
	boom=move_toward(boom,1.0 if on else 0.0,dt/(.55 if on else .9))
	if boom<=0.0:return
	boom_v+=((goal-boom_at)*17.0-boom_v*8.0)*dt
	boom_at+=boom_v*dt
	boom_at=goal+(boom_at-goal).limit_length(1.3)
	blow_v+=(-blow*420.0-blow_v*17.0)*dt
	blow+=blow_v*dt
	var w=smoothstep(0.0,1.0,boom)
	var at=boom_at+BOOM*wide
	var from=cam.global_transform
	cam.position=from.origin.lerp(at,w)+blow*w*blow_scale
	var target=Basis.looking_at((boom_at+blow*.35-at).normalized(),Vector3.UP)
	cam.basis=Basis(from.basis.get_rotation_quaternion().slerp(target.get_rotation_quaternion(),w))
	cam.fov=lerpf(cam.fov,BOOM_FOV,w)
	if w>.5:shot="hold"

var cam:Camera3D
var look=Vector3(0,.8,0)
var fov=FOV_WIDE
var punch=0.0            # extra zoom-in impulse, decays
var shake=0.0
var cut_t=0.0
var crane=false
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
	# Action zoom: stay inside the rails, on the side with room (south by
	# default) so the far crowd is the backdrop.
	var side=-1.0 if c.z>1.5 else 1.0
	if absf(n.z)<.35:side=-1.0 if c.z>1.5 else 1.0
	cut_pos=c+n*side*CUT_DIST+Vector3(0,CUT_HEIGHT,0)
	cut_pos.x=clampf(cut_pos.x,Gallery.X0+.5,Gallery.X1-.5)
	cut_pos.z=clampf(cut_pos.z,-(Gallery.RAIL_Z-.7),Gallery.RAIL_Z-.7)   # inside the rails, never in the galleries
	# If the rail shortens the boom, slide downfield for an oblique view.
	if cut_pos.distance_to(c)<8.0:
		cut_pos.x=c.x+(6.5 if c.x<Gallery.X1-7.0 else -6.5)
	cut_look=c+hv*.9+Vector3(0,1.5,0)
	cut_fov=55.0
	cut_t=secs

func plan(s:Dictionary)->Dictionary:
	var b:Vector3=s.b
	var p:Vector3=s.p
	var hv:Vector3=s.hv
	var d=b.distance_to(p)
	var mid=(b+p)*.5+Vector3(0,.8,0)
	var out={"look":mid,"fov":FOV_WIDE,"rate":2.6,"zoom":1.8,"shot":"wide"}
	if not s.started:
		# Establishing telecast: whole wide lane, gate centred at the far end.
		out.look=Vector3(-4.5,3.0,0)
		out.fov=FOV_WIDE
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
			out.fov=42.0
			out.rate=3.5
			out.shot="gate"
		"charge","escape":
			var lead=1.6+s.spd*.28
			out.look=b+hv*lead+Vector3(0,.9,0)
			if d<9.0:out.look=out.look.lerp(mid,.35)
			out.fov=lerpf(40.0,34.0,clampf(s.spd/8.0,0,1))
			if s.st=="escape":
				# Bull running at the tower: track it directly, no lead, or the
				# fit solver blows the lens wide as it nears the camera.
				out.look=b+Vector3(0,.9,0)
				out.fov=30.0
			out.rate=6.5
			out.zoom=2.4
			out.shot="track"
		"windup","display","intimidate","kick","circle","hook","toss","counter":
			out.look=b.lerp(p,.3 if d<7.0 else 0.0)+Vector3(0,.9,0)
			out.fov=FOV_MED+4.0-(6.0 if s.st in ["windup","hook","kick","toss"] else 0.0)
			out.rate=4.2
			out.zoom=2.6
			out.shot="close"
		"recover","pivot":
			out.look=mid
			out.fov=lerpf(FOV_MED,FOV_WIDE,clampf(d/12.0,0,1))
			out.rate=3.6
			out.shot="mid"
		_:
			# No action: stay on the wide telecast, look held near the lane axis
			# so the shot stays directly straight like the north-star image.
			out.look=Vector3(clampf(mid.x,-6.0,6.0),2.2,clampf(mid.z,-2.2,2.2))
			out.fov=FOV_WIDE
			out.rate=2.6
			out.shot="wide"
	# Close work: near enough to read his head and Veeran's feet.
	if d<6.0 and out.shot in ["wide","mid"] and s.st not in ["emerge","brake","escape","calm"]:
		out.look=mid
		out.fov=26.0
		out.rate=3.2
		out.shot="mid"
	return out

# Smallest horizontal fov (degrees) that keeps every point inside the safe part of the frame.
# Safe zone: 88% of the half width, 76% of the half height (HUD bars and the lower-third banner).
static func fit_fov(pos:Vector3,look:Vector3,pts:Array,aspect:float)->float:
	if pts.is_empty():return 0.0
	var basis=Basis.looking_at((look-pos).normalized(),Vector3.UP)
	var inv=basis.inverse()
	var need=0.0
	for pt in pts:
		var l=inv*(pt-pos)
		var depth=maxf(-l.z,.5)
		need=maxf(need,absf(l.x)/depth/.88)
		need=maxf(need,absf(l.y)/depth*aspect/.76)
	return rad_to_deg(2.0*atan(need))

func update(dt:float,s:Dictionary):
	clock+=dt
	var aspect=16.0/9.0
	var vp=cam.get_viewport()
	if vp!=null and vp.get_visible_rect().size.y>0:aspect=vp.get_visible_rect().size.x/vp.get_visible_rect().size.y
	var pl=plan(s)
	shot=pl.shot
	# Veeran and the bull stay in frame unless the bull is escaping.
	var pts=[]
	if s.started:
		var up=Vector3(0,1.0,0)
		pts.append(s.b+up)
		if shot=="gate":pts.append(Vector3(-9.85,6.6,0))
		if s.st!="escape":
			pts.append(s.p+up+Vector3(0,s.air,0))
			if s.st=="charge":pts.append(s.b+s.hv*2.5+up)
	if pts.size()>=2 and pl.shot in ["close","track","mid","wide","air"]:
		var mid=(s.b+s.p)*.5+Vector3(0,.9,0)
		pl.look=mid.lerp(s.b+Vector3(0,.9,0),.25)
	pl.fov=maxf(pl.fov,fit_fov(TOWER,pl.look,pts,aspect))
	look=look.lerp(pl.look,1.0-exp(-dt*pl.rate))
	var k=pl.zoom*1.45 if pl.fov>fov else pl.zoom*.72
	fov=move_toward(fov,lerpf(fov,pl.fov,1.0-exp(-dt*k)),dt*32.0)
	var safe=fit_fov(TOWER,look,pts,aspect)
	fov=clampf(maxf(fov,safe),8.0,75.0)
	punch=lerpf(punch,0.0,1.0-exp(-dt*5.5))
	var jitter=Vector3(sin(clock*91.0),cos(clock*77.0),0)*shake*.012
	if cut_t>0.0:
		cut_t-=dt
		if pts.size()>=2:
			var centre=(s.b+s.p)*.5+s.hv*.45+Vector3.UP*(1.25+s.air*.5)
			cut_look=cut_look.lerp(centre,1.0-exp(-dt*6.0))
			pts.append(s.b+s.hv*1.25)
			pts.append(s.b-s.hv*1.25)
			pts.append(s.p+Vector3.UP*(1.85+s.air))
		var required=fit_fov(cut_pos,cut_look,pts,aspect)
		cut_fov=maxf(lerpf(cut_fov,50.0,1.0-exp(-dt*1.3)),required)
		cam.position=cut_pos
		cam.look_at(cut_look)
		cam.fov=minf(maxf(required,cut_fov-punch*.5),85.0)
		shot="iso"
	elif over_the_back(s):
		var mid=(s.b+s.p)*.5+Vector3(0,.9,0)
		cam.position=mid+CRANE+Vector3(0,.12*sin(clock*.9),0)
		cam.look_at(mid)
		cam.fov=CRANE_FOV-punch*.5
		shot="crane"
	else:
		cam.position=TOWER
		cam.look_at(look)
		cam.fov=clampf(fov-punch,minf(safe,75.0),75.0)
	cam.rotate_object_local(Vector3.RIGHT,jitter.y)
	cam.rotate_object_local(Vector3.UP,jitter.x)
	ride(dt,s)

# True while the bull hides the held player from the tower. Two limits stop flicker.
func over_the_back(s:Dictionary)->bool:
	if not s.caught or s.get("struggle",false):
		crane=false
		return false
	var away:Vector3=s.p-s.b
	away.y=0
	var to_tower:Vector3=TOWER-s.b
	to_tower.y=0
	var facing=away.normalized().dot(to_tower.normalized())
	crane=facing<(.35 if crane else .05)
	return crane

var flight_fov=55.0
func flight_angle(flight,hv:Vector3):
	flight_fov=55.0
	var centre=flight.origin+flight.travel*.45
	var normal=Vector3(-hv.z,0,hv.x).normalized()
	if normal.z<0:normal=-normal
	if centre.z>1.5:normal=-normal
	var pos=centre+normal*7.0+Vector3.UP*6.6-hv*.85
	pos.x=clampf(pos.x,Gallery.X0+.6,Gallery.X1-.6)
	pos.z=clampf(pos.z,-Gallery.RAIL_Z+.7,Gallery.RAIL_Z-.7)
	if pos.distance_to(centre)>5.7:cut_pos=pos
	cut_look=centre+Vector3.UP*1.45

# Follow the rendered pelvis, including the horn clearance and the skid.
func frame_flight(flight,bull:Vector3,heading:Vector3):
	if shot!="iso":return
	var target=bull.lerp(flight.point(0),.58)+Vector3.UP*.51
	var pts=[bull-heading*1.3,bull+heading*1.3,bull+Vector3.UP*2.0]
	for i in flight.points.size():pts.append(flight.point(i))
	var aspect=cam.get_viewport().get_visible_rect().size.aspect()
	var need=fit_fov(cut_pos,target,pts,maxf(aspect,19.5/9.0))
	cam.look_at(target)
	var lens=maxf(55.0,need+4.0)
	flight_fov=maxf(need,lerpf(flight_fov,lens,.075))
	cam.fov=clampf(flight_fov,50,105)
	cam.rotate_object_local(Vector3.RIGHT,sin(clock*91.0)*shake*.038)
