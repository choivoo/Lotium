// Stylized water: depth-tinted color, soft shoreline foam band, gentle waves, toon sun glint.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;  // no depth write: we read the scene depth below

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec4 shallow_color : source_color = vec4(0.42, 0.78, 0.80, 1.0);
uniform vec4 deep_color : source_color = vec4(0.13, 0.36, 0.55, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform float depth_range = 3.5;
uniform float foam_width = 0.9;
uniform float wave_height = 0.08;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(world_pos.x * 0.35 + TIME * 1.1) + sin(world_pos.z * 0.27 + TIME * 0.8)) * wave_height;
}

void fragment() {
	float scene_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	scene_view.xyz /= scene_view.w;
	float thickness = max(VERTEX.z - scene_view.z, 0.0);  // view-space distance water->floor

	float t = smoothstep(0.0, depth_range, thickness);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, t);
	float ripple = vnoise(world_pos.xz * 0.6 + vec2(TIME * 0.25, TIME * 0.18));
	float foam = step(thickness, foam_width * (0.55 + 0.6 * ripple));
	col = mix(col, foam_color.rgb, foam);

	ALBEDO = col;
	ALPHA = mix(0.72, 0.94, t);
	ALPHA = max(ALPHA, foam);
	ROUGHNESS = 0.25;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.1, 0.1, ndl) * smoothstep(0.4, 0.6, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(0.55, 1.0, lit);
	vec3 h = normalize(LIGHT + VIEW);
	float glint = smoothstep(0.985, 0.99, dot(NORMAL, h));
	SPECULAR_LIGHT += LIGHT_COLOR / PI * glint * 0.8 * lit;
}
