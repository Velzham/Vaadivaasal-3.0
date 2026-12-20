shader_type spatial;
// Zebra bandana cloth (player reference, Vi 21 Dec 2026), round 2: the
// reference is a WIDE head cloth with broad, irregular zebra stripes, not
// the thin evenly-striped ring of round 1. Stripes run around the band
// (UV.x = around the head, UV.y = across the band height on the custom
// ribbon mesh built in character_skin.gd), widths wobble with smooth
// noise, edges are soft, and a faint dust mottle breaks the flat cloth.
// Colours are palette tokens passed as uniforms; nothing hardcoded.
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled;

uniform vec4 stripe_dark : source_color = vec4(0.05, 0.045, 0.045, 1.0);
uniform vec4 stripe_light : source_color = vec4(0.96, 0.94, 0.90, 1.0);
uniform vec4 dust_color : source_color = vec4(0.79, 0.60, 0.39, 1.0);
uniform vec4 rim_color : source_color = vec4(0.82, 0.41, 0.12, 1.0);
uniform float stripe_count = 19.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	// Wavy, irregular stripe phase: broad bands that lean and pinch like
	// printed cloth wrapped around a head.
	float wobble = (vnoise(vec2(UV.x * 7.0, UV.y * 1.6)) - 0.5) * 0.55
		+ sin(UV.y * 5.2 + UV.x * 12.0) * 0.05;
	float s = fract(UV.x * stripe_count + wobble + UV.y * 0.22);
	float band = smoothstep(0.34, 0.46, s) * (1.0 - smoothstep(0.86, 0.97, s));
	vec3 base = mix(stripe_dark.rgb, stripe_light.rgb, band);
	// Soft dust mottle + slight darkening toward the lower edge.
	float dust = smoothstep(0.55, 0.9, vnoise(UV * vec2(9.0, 3.0) + 4.7));
	base = mix(base, dust_color.rgb, dust * 0.16);
	base *= 0.92 + 0.08 * UV.y;
	ALBEDO = base;
	ROUGHNESS = 0.90;
	SPECULAR = 0.18;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * fres * 0.03;
}
