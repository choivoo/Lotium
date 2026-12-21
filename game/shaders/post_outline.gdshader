// Screen-space outline: depth + normal edge detection on a full-screen quad parented to the
// camera (src/world/post_outline.gd). Forward+ only. Works on flat-shaded low-poly meshes where
// inverted-hull outlines crack.
// It is a pure alpha overlay (no screen texture!) drawn first in the transparent pass
// (render_priority -128), so water/VFX draw over it. Sampling the screen texture would move it to
// the end of the transparent pass and erase every transparent object behind it.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;

uniform vec4 line_color : source_color = vec4(0.13, 0.10, 0.12, 1.0);
uniform float line_opacity : hint_range(0.0, 1.0) = 0.62;
uniform float thickness = 1.0;
uniform float depth_threshold = 0.06;
uniform float normal_threshold = 0.55;
uniform float fade_start = 60.0;
uniform float fade_end = 220.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 ndc = vec4(uv * 2.0 - 1.0, d, 1.0);
	vec4 view = inv_proj * ndc;
	return -view.z / view.w;
}

vec3 view_normal(vec2 uv) {
	return texture(normal_tex, uv).xyz * 2.0 - 1.0;
}

void fragment() {
	vec2 px = thickness / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	float d0 = linear_depth(uv, INV_PROJECTION_MATRIX);
	vec3 n0 = view_normal(uv);

	float depth_edge = 0.0;
	float normal_edge = 0.0;
	vec2 offs[4] = vec2[](vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y));
	for (int i = 0; i < 4; i++) {
		float d = linear_depth(uv + offs[i], INV_PROJECTION_MATRIX);
		// relative depth difference, only from the far side to avoid double lines
		depth_edge = max(depth_edge, (d - d0) / max(d0, 0.001));
		normal_edge = max(normal_edge, 1.0 - dot(n0, view_normal(uv + offs[i])));
	}
	float edge = max(step(depth_threshold, depth_edge), step(normal_threshold, normal_edge));
	edge *= 1.0 - smoothstep(fade_start, fade_end, d0);

	ALBEDO = line_color.rgb;
	ALPHA = edge * line_opacity;
}
