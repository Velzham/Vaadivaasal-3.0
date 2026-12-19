class_name Gallery
extends RefCounted
# Placeholder spectator galleries and rails. Both long sides come from one layout, mirrored, so they match.
# Cheap for mobile: boxes batch by material in arena.field(), all people are one MultiMesh (one draw call),
# no shadows, no textures. Replace the person mesh later; the layout and shader hooks stay.
# Units: metres. The play area is z -4.9..4.9, so the rail sits at 5.9 and leaves a wide margin of sand.
const RAIL_Z=5.9
const X0=-9.6
const X1=11.6
const TIERS=3
const TIER_Z0=6.9          # centre of the first tier
const TIER_D=1.0
const TIER_RISE=.55
const SPACING=.8
const PALETTE=["c33724","fff3cd","193d38","e6a361","2f7d6b","e0a02b","6a3b8c","3b6fb0","a8472a","f4d596"]

static func build(arena):
	for side in [-1,1]:
		var z=side*RAIL_Z
		for i in range(int(X0/.72),int(X1/.72)+1):
			arena.box(Vector3(i*.72,.23,z),Vector3(.72,.46,.38),arena.IVORY if i%2 else arena.RED)
			if i%2==0:
				arena.box(Vector3(i*.72,.62,z),Vector3(.17,1.24,.18),"744629")
				arena.box(Vector3(i*.72,1.26,z),Vector3(.19,.1,.2),arena.GOLD)
		var mid=(X0+X1)*.5
		for h in [.72,1.06]:
			arena.box(Vector3(mid,h,z),Vector3(X1-X0,.1,.1),"90502c")
		# Tiers, back wall and bunting.
		for k in TIERS:
			var tz=side*(TIER_Z0+k*TIER_D)
			var h=TIER_RISE*(k+1)
			arena.box(Vector3(mid,h*.5,tz),Vector3(X1-X0,h,TIER_D),["ae5429","c77f38","ae5429"][k])
			arena.box(Vector3(mid,h+.02,tz-side*(TIER_D*.5-.04)),Vector3(X1-X0,.06,.08),arena.GOLD)
		var wz=side*(TIER_Z0+TIERS*TIER_D+.2)
		arena.box(Vector3(mid,1.9,wz),Vector3(X1-X0,3.8,.3),arena.TEAL)
		arena.box(Vector3(mid,3.85,wz),Vector3(X1-X0,.14,.4),arena.GOLD)
		for i in range(int(X0/.9),int(X1/.9)+1):
			arena.box(Vector3(i*.9,3.2-.12*abs(sin(i*.8)),wz-side*.2),Vector3(.2,.3,.05),[arena.GOLD,"627926",arena.RED,"36622a"][i%4])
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
			var pos=Vector3(-11.0-j*.86,0,side*2.82) if j<2 else Vector3(-8.7+(j-2)*.84,0,side*5.38)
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
	node.custom_aabb=AABB(Vector3(-14,0,-12),Vector3(30,6,24))
	arena.add_child(node)
