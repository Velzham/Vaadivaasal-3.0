shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back;
// Power aura for the bull (material_overlay) and its after-image ghosts.
// intensity 0..1, sweep -1 off or 0..1 = a band of light rising through the body (Zelda power-up),
// ghost 1 = after-image copy that fades with intensity.
uniform float intensity=0.0;
uniform float sweep=-1.0;
uniform float ghost=0.0;
uniform vec3 tint:source_color=vec3(1.0,.62,.12);
uniform vec3 hot:source_color=vec3(1.0,.2,.08);
uniform float base_y=0.0;
varying float wy;
void vertex(){
	wy=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
	VERTEX+=NORMAL*(.015+.03*intensity)*(1.0-ghost);
}
float hash(float x){return fract(sin(x*127.1)*43758.5453);}
void fragment(){
	float f=pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),2.2);
	float h=wy-base_y;
	float streak=smoothstep(.55,1.,sin(h*13.-TIME*7.+hash(floor(h*3.))*6.));
	float band=0.;
	if(sweep>=0.){float d=(h-sweep*2.3)*4.5;band=exp(-d*d);}
	float e=(f*1.35+streak*.32+band*1.05)*mix(.24,1.,smoothstep(.14,.88,h));
	vec3 c=mix(tint,hot,clamp(streak*.6+f*.3,0.,1.));
	c=mix(c,vec3(1.,.95,.7),clamp(band,0.,1.));
	ALBEDO=c*e*intensity*(1.0+ghost*.2);
	ALPHA=clamp(e*intensity,0.,1.)*mix(1.0,.7,ghost);
}
