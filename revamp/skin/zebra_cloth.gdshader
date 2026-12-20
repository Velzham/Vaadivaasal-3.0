shader_type spatial;
// Zebra bandana cloth (player reference, Vi 21 Dec 2026): black/white wavy
// stripes from torus/box UVs, same matte wrap lighting as stylised_skin.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 stripe_dark : source_color = vec4(0.05, 0.045, 0.045, 1.0);
uniform vec4 stripe_light : source_color = vec4(0.96, 0.94, 0.90, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.62, 0.25, 1.0);
uniform float stripe_count = 19.0;

void fragment() {
	float wave = sin(UV.y * 18.0 + sin(UV.x * 6.28318 * 3.0) * 1.2) * 0.045;
	float s = fract(UV.x * stripe_count + wave);
	float band = smoothstep(0.42, 0.52, s) * (1.0 - smoothstep(0.90, 1.0, s));
	vec3 base = mix(stripe_dark.rgb, stripe_light.rgb, band);
	ALBEDO = base;
	ROUGHNESS = 0.88;
	SPECULAR = 0.22;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * fres * 0.045;
}
