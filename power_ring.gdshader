shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled;
// Ground rings. mode 0: rings contract into the bull (power charge). mode 1: one ring expands (power release).
uniform float mode=0.0;
uniform float progress=0.0;   // mode 1: 0..1
uniform float intensity=1.0;
uniform vec3 tint:source_color=vec3(1.0,.6,.12);
float pulse(float d){return exp(-d*d);}
void fragment(){
	vec2 q=UV*2.0-1.0;
	float r=length(q);
	float a=0.;
	if(mode<.5){
		for(int i=0;i<3;i++){
			float ph=fract(TIME*1.5+float(i)/3.);
			float rr=mix(1.0,.18,ph);
			a+=pulse((r-rr)*14.)*(1.0-ph)*(ph*3.0>1.0?1.:ph*3.);
		}
		a*=1.0-smoothstep(.85,1.,r);
	}else{
		float rr=progress*1.0;
		a=pulse((r-rr)*(17.+12.*progress))*(1.0-progress);
		a+=pulse((r-rr*.78)*20.)*(1.0-progress)*.5;
	}
	ALBEDO=tint*a*intensity*mix(1.25,.78,mode);
	ALPHA=clamp(a*intensity,0.,1.);
}
