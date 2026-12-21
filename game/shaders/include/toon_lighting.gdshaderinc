// Shared cel-shading light model for Lotium. Include from spatial shaders that declare
// the uniforms below (use TOON_UNIFORMS macro block by copy, Godot has no uniform export from includes).

uniform vec4 shadow_tint : source_color = vec4(0.52, 0.58, 0.82, 1.0);
uniform float shade_threshold : hint_range(-1.0, 1.0) = 0.05;
uniform float shade_softness : hint_range(0.0, 0.5) = 0.03;
uniform float shadow_softness : hint_range(0.0, 0.5) = 0.08;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.35;
uniform float rim_width : hint_range(0.0, 1.0) = 0.72;
uniform float spec_strength : hint_range(0.0, 2.0) = 0.0;
uniform float spec_glossiness : hint_range(1.0, 128.0) = 24.0;

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, ndl);
	float shadow = smoothstep(0.5 - shadow_softness, 0.5 + shadow_softness, ATTENUATION);
	float lit = band * shadow;
	vec3 light_col = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// Colored, never-black shadows: shadowed side keeps a cool tint of the key light.
		DIFFUSE_LIGHT += light_col * mix(shadow_tint.rgb * 0.45, vec3(1.0), lit);
	} else {
		DIFFUSE_LIGHT += light_col * lit;
	}
	float rim = smoothstep(rim_width - 0.02, rim_width + 0.02, 1.0 - dot(NORMAL, VIEW)) * lit;
	SPECULAR_LIGHT += light_col * rim * rim_strength * ALBEDO;
	if (spec_strength > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float s = pow(max(dot(NORMAL, h), 0.0), spec_glossiness);
		SPECULAR_LIGHT += light_col * smoothstep(0.48, 0.52, s) * spec_strength * lit;
	}
}
