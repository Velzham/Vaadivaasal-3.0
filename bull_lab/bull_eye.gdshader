shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform float blink = 0.0;
uniform vec2 gaze = vec2(0.0);

void fragment() {
	// Coordinates travel with the skinned eyelids. Keep the pupil horizontal.
	vec2 p = UV * 2.0 - 1.0;
	float rim = length(p);
	ALPHA = 1.0-smoothstep(0.54,0.83,rim);
	float edge = pow(max(0.0, 1.0 - pow(abs(p.x)/0.56, 1.7)), 0.73);
	float upper = 0.42 * edge - blink * 0.81 * edge;
	float lower = -0.39 * edge;
	float aperture = min(upper-p.y,p.y-lower);
	float open = smoothstep(-0.032, 0.035, aperture) * (1.0-smoothstep(0.49,0.56,abs(p.x)));
	vec2 iris = p - gaze;
	float radius = length(iris * vec2(1.0,0.67));
	float pupil = 1.0-smoothstep(0.82,1.04,length(iris/vec2(0.303,0.178)));
	vec3 brown = vec3(0.25,0.163,0.099) * (0.68+0.32*smoothstep(-0.2,0.23,-p.y));
	vec3 globe = mix(brown,vec3(0.052,0.039,0.033),smoothstep(0.23,0.41,radius));
	globe = mix(globe,vec3(0.021,0.019,0.017),pupil);
	vec3 lid = mix(vec3(0.11,0.085,0.075),vec3(0.22,0.186,0.164),smoothstep(0.0,0.24,-aperture));
	ALBEDO = mix(lid,globe,open);
	ROUGHNESS = mix(0.88,0.34,open);
	SPECULAR = mix(0.1,0.24,open);
	float glint = 1.0-smoothstep(0.0,1.0,length((iris-vec2(0.125,0.13))/vec2(0.044,0.067)));
	EMISSION = vec3(0.48,0.52,0.54)*glint*open;
}
