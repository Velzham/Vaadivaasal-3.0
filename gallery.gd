class_name Gallery
extends RefCounted
# Spectator galleries and rails, north-star remodel (Vi, 21 Dec 2026): the
# Vaadivaasal lane is WIDE with ample play space, barricades far apart, crowd
# stands beyond, crimson flags and banner panels along both rails. Both long
# sides come from one layout, mirrored, so they match. Colours come from the
# arena palette tokens (Sunrise Crimson); crowd cloth stays festive.
# Cheap for mobile: boxes batch by material in arena.field(), all people are
# one MultiMesh (one draw call), no shadows, no textures.
# Units: metres. Play bounds are z -4.9..4.9; rails sit at 7.4 so bull and
# player have a wide margin of sand to move and play in.
const RAIL_Z=7.4
const X0=-10.4
const X1=13.2
const TIERS=4
const TIER_Z0=8.5          # centre of the first tier
const TIER_D=1.05
const TIER_RISE=.55
const SPACING=.8
const PALETTE=["f5efe0","d2691e","d4af37","8b0000","00e5ff","e10600","fff3cd","18ffff","a8472a","f4d596"]

static func build(arena):
	# Palette token hexes from the arena (Sunrise Crimson, changeable).
	var bone=arena.tok("base")
	var ice=arena.tok("ice")
	var cyan=arena.tok("secondary")
	var warm=arena.tok("warm")
	var gold=arena.tok("gold")
	var crimson=arena.tok("crimson")
	var accent=arena.tok("accent")
	var bamboo="b97946"
	var timber="744629"
	var panels=[bone,cyan,bone,crimson,bone,warm]
	for side in [-1,1]:
		var z=side*RAIL_Z
		# Banner barricade panels along the rail (concept: JALLIKATTU boards).
		var pi=0
		var x=X0
		while x<X1:
			arena.box(Vector3(x+1.1,.62,z),Vector3(2.2,1.24,.12),panels[pi%panels.size()])
			arena.box(Vector3(x+1.1,1.3,z),Vector3(2.24,.12,.16),gold)
			arena.box(Vector3(x,.85,z),Vector3(.18,1.7,.18),timber)
			pi+=1
			x+=2.2
		var mid=(X0+X1)*.5
		for h in [1.42,1.72]:
			arena.box(Vector3(mid,h,z),Vector3(X1-X0,.09,.09),bamboo)
		# Crimson flags on poles above the rail, alternating banner drops.
		var fx=X0+1.2
		var fi=0
		while fx<X1:
			arena.box(Vector3(fx,2.6,z+side*.25),Vector3(.09,3.6,.09),timber)
			var flag=arena.box(Vector3(fx+.62,3.95,z+side*.25),Vector3(1.25,.72,.05),accent if fi%2==0 else crimson)
			flag.rotation.y=side*.18
			arena.box(Vector3(fx,4.48,z+side*.25),Vector3(.16,.16,.16),gold)
			if fi%2==1:
				arena.box(Vector3(fx+1.5,2.5,z+side*.18),Vector3(.62,1.9,.05),bone if fi%4==1 else ice)
			fi+=1
			fx+=3.1
		# Crowd tiers, back wall and bunting in sunrise colours.
		for k in TIERS:
			var tz=side*(TIER_Z0+k*TIER_D)
			var h=TIER_RISE*(k+1)
			arena.box(Vector3(mid,h*.5,tz),Vector3(X1-X0,h,TIER_D),[warm,gold,warm,crimson][k])
			arena.box(Vector3(mid,h+.02,tz-side*(TIER_D*.5-.04)),Vector3(X1-X0,.06,.08),gold)
		var wz=side*(TIER_Z0+TIERS*TIER_D+.25)
		arena.box(Vector3(mid,2.3,wz),Vector3(X1-X0,4.6,.3),crimson)
		arena.box(Vector3(mid,4.68,wz),Vector3(X1-X0,.16,.42),gold)
		arena.box(Vector3(mid,3.9,wz-side*.2),Vector3(X1-X0,.5,.06),bone)
		for i in range(int(X0/.9),int(X1/.9)+1):
			arena.box(Vector3(i*.9,3.35-.12*abs(sin(i*.8)),wz-side*.24),Vector3(.2,.3,.05),[gold,warm,accent,cyan][i%4])
	_crowd(arena)

static func person_mesh()->ArrayMesh:
	var v=PackedVector3Array()
	var n=PackedVector3Array()
	var c=PackedColorArray()
	var uv=PackedVector2Array()
	var idx=PackedInt32Array()
	# part, x, y, z centre, size, tilt about z, arm flag
	var parts=[
		[.5,Vector3(-.1,.4,0),Vector3(.13,.8,.14),0.0,0.0,Color(.93,.88,.78)],
		[.5,Vector3(.1,.4,0),Vector3(.13,.8,.14),0.0,0.0,Color(.93,.88,.78)],
		[1.0,Vector3(0,1.08,0),Vector3(.42,.56,.25),0.0,0.0,Color.WHITE],
		[0.0,Vector3(0,1.5,0),Vector3(.22,.24,.22),0.0,0.0,Color.WHITE],
		[.25,Vector3(0,1.64,-.01),Vector3(.24,.08,.24),0.0,0.0,Color.WHITE],
		[0.0,Vector3(-.34,1.52,.02),Vector3(.09,.52,.09),.42,1.0,Color.WHITE],
		[0.0,Vector3(.34,1.52,.02),Vector3(.09,.52,.09),-.42,1.0,Color.WHITE]]
	for p in parts:
		var basis=Basis(Vector3.BACK,p[3])
		var col=Color(p[5].r,p[5].g,p[5].b,p[0])
		var s:Vector3=p[2]*.5
		# Faceted heads and shirts, narrower at the chin and waist.
		var sides=6 if p[0]!=.5 and p[4]==0.0 else 4
		var base=v.size()
		for row in 2:
			var taper=.74 if row==0 and sides==6 and p[0]!=.25 else 1.0
			for k in sides:
				var angle=TAU*(k+.5)/sides
				var radial=Vector3(cos(angle),0,sin(angle))
				v.append(basis*((radial*taper+Vector3.UP*(2*row-1))*s)+p[1])
				n.append(basis*radial)
				c.append(col)
				uv.append(Vector2(p[4],p[0]))
		for k in sides:
			var a=base+k
			var b=base+(k+1)%sides
			idx.append_array([a,b,a+sides,b,b+sides,a+sides])
		for k in range(1,sides-1):
			idx.append_array([base,base+k+1,base+k,base+sides,base+sides+k,base+sides+k+1])
	var arr=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v
	arr[Mesh.ARRAY_NORMAL]=n
	arr[Mesh.ARRAY_COLOR]=c
	arr[Mesh.ARRAY_TEX_UV]=uv
	arr[Mesh.ARRAY_INDEX]=idx
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return m

static func _crowd(arena):
	var rng=RandomNumberGenerator.new()
	rng.seed=7
	var spots=[]
	for k in TIERS:
		var x=X0+.4+(k%2)*.4
		while x<X1-.3:
			if rng.randf()>.07:
				spots.append({"x":x+rng.randf_range(-.08,.08),"k":k,"yaw":rng.randf_range(-.2,.2),"s":rng.randf_range(.93,1.07),
					"col":Color(PALETTE[rng.randi()%PALETTE.size()]),"ph":rng.randf()})
			x+=SPACING
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=person_mesh()
	mm.instance_count=(spots.size()+4)*2
	var i=0
	for side in [-1,1]:
		# Two gate handlers and a pair of waiting competitors behind each rail.
		for j in 4:
			var pos=Vector3(-11.0-j*.86,0,side*2.82) if j<2 else Vector3(-8.7+(j-2)*.84,0,side*6.75)
			var yaw=PI if side>0 else 0.0
			mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,yaw+.27*side),pos))
			var shirt=Color("e1a331" if j<2 else "eee8cc")
			shirt.a=.13*j
			mm.set_instance_custom_data(i,shirt)
			i+=1
		for sp in spots:
			var pos=Vector3(sp.x,TIER_RISE*(sp.k+1),side*(TIER_Z0+sp.k*TIER_D))
			# People face the arena. The mesh looks along +z.
			var yaw=(PI if side==1 else 0.0)+sp.yaw
			mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*sp.s),pos))
			mm.set_instance_custom_data(i,Color(sp.col.r,sp.col.g,sp.col.b,fposmod(sp.ph+side*.21,1.0)))
			i+=1
	var node=MultiMeshInstance3D.new()
	node.multimesh=mm
	var mat=ShaderMaterial.new()
	mat.shader=load("res://crowd.gdshader")
	arena.crowd_material=mat
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb=AABB(Vector3(-16,0,-15),Vector3(34,7,30))
	arena.add_child(node)
