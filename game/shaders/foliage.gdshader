// Lotium foliage: cel shading + world-space wind sway driven by global wind uniforms
// (set by the Weather system). Weight grows with height so trunks/roots stay planted.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

#include "res://shaders/include/toon_lighting.gdshaderinc"

global uniform vec2 wind_direction;
global uniform float wind_strength;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float sway_amount = 0.12;
uniform float sway_start_height = 1.5;
uniform float sway_full_height = 4.5;
uniform float sway_speed = 1.3;
uniform float flutter_amount = 0.03;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float weight = smoothstep(sway_start_height, sway_full_height, world_pos.y - origin.y);
	float phase = dot(origin.xz, vec2(0.37, 0.21));
	float primary = sin(TIME * sway_speed + phase) * 0.5 + 0.5;
	float gust = sin(TIME * 0.31 + phase * 0.5) * 0.5 + 0.5;
	vec2 dir = normalize(wind_direction + vec2(1e-4));
	vec2 bend = dir * wind_strength * sway_amount * weight * (primary * 0.7 + gust * 0.6);
	float flutter = sin(TIME * 7.0 + dot(world_pos, vec3(3.1, 1.7, 2.3))) * flutter_amount * wind_strength * weight;
	vec3 offset_world = vec3(bend.x, -length(bend) * 0.25 + flutter, bend.y);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * offset_world;
}

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
