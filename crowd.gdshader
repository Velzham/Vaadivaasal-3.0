shader_type spatial;
render_mode cull_back;
// Placeholder crowd. One MultiMesh, no textures. Per instance (INSTANCE_CUSTOM): rgb = cloth colour, a = phase seed.
// Vertex COLOR.a codes the part: 0 skin, .25 hair, .5 fixed cloth (legs), 1 tinted cloth (torso).
// UV.x = 1 marks the arms, which wave in a cheer. Everything bounces a little.
varying vec3 tint;
varying float part;
varying vec3 skin_c;
varying vec3 cloth;
float hash(float x){return fract(sin(x*91.3458)*47453.5453);}
void vertex(){
	float seed=INSTANCE_CUSTOM.a;
	float rate=5.0+3.0*hash(seed*7.0);
	float t=TIME*rate+seed*40.0;
	VERTEX.y+=.035*abs(sin(t));
	if(UV.x>.5){
		float side=VERTEX.x>0.?1.:-1.;
		float up=max(VERTEX.y-1.15,0.);
		VERTEX.y+=.06*sin(t+side*1.2)*up;
		VERTEX.x+=side*.06*sin(t*.5+side)*up;
	}
	tint=INSTANCE_CUSTOM.rgb;
	part=UV.y;
	float skin=mix(.28,.78,hash(seed*3.0));
	skin_c=vec3(skin,skin*.68,skin*.5);
	cloth=COLOR.rgb;
}
void fragment(){
	vec3 c=skin_c;
	if(part>.9)c=tint;
	else if(part>.45)c=cloth;
	else if(part>.2)c=vec3(.1,.07,.06);
	ALBEDO=c;
	ROUGHNESS=1.0;
}
