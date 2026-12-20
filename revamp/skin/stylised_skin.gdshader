shader_type spatial;
// Stylised animated-film skin/hide (docs/ART_BIBLE.md): smooth matte with a
// soft subsurface approximation. Albedo is baked per-vertex by
// CharacterSkin (revamp/skin/character_skin.gd); vertex alpha carries
// roughness (skin ~0.5, cloth ~0.92, horn ~0.35). Wrap lighting softens the
// terminator and a warm fresnel rim fakes subsurface glow + sunrise rim.
// gl_compatibility has no true SSS, hence the approximation.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 rim_color : source_color = vec4(1.0, 0.62, 0.25, 1.0);
uniform float rim_amount = 0.32;

void fragment() {
	vec3 base = COLOR.rgb;
	ALBEDO = base;
	ROUGHNESS = clamp(COLOR.a, 0.08, 1.0);
	SPECULAR = clamp(0.62 - 0.42 * COLOR.a, 0.12, 0.6);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Warm wrap glow through thin/edge areas (ears, muzzle, shoulders).
	EMISSION = (rim_color.rgb * 0.55 + base) * fres * rim_amount;
}
