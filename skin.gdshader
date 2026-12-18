shader_type spatial;
// Veeran: vertex-painted garments. Only the skin key colour is remapped to a natural brown.
uniform vec3 skin_key = vec3(0.345, 0.086, 0.027);
uniform vec3 skin_tone : source_color = vec3(0.30, 0.17, 0.10);
uniform float rim_power = 2.6;
uniform float rim_amount = 0.22;
void fragment() {
	float w = 1.0 - smoothstep(0.04, 0.16, distance(COLOR.rgb, skin_key));
	vec3 base = mix(COLOR.rgb, skin_tone * (0.78 + 0.5 * COLOR.r), w);
	ALBEDO = base;
	ROUGHNESS = mix(0.87, 0.58, w);
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = base * r * rim_amount * (0.4 + 0.6 * w);
}
