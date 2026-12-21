// Lotium terrain: faceted low-poly look from screen derivatives (meshes ship smooth/shared verts),
// slope-based grass/rock split with layered cliff strata, dry-grass patches, shore sand.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

#include "res://shaders/include/toon_lighting.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);  // import tint (unused, keeps mapping uniform)
uniform vec4 grass_color : source_color = vec4(0.47, 0.66, 0.31, 1.0);
uniform vec4 grass_dry_color : source_color = vec4(0.66, 0.70, 0.36, 1.0);
uniform vec4 grass_dark_color : source_color = vec4(0.36, 0.55, 0.28, 1.0);
uniform vec4 rock_color : source_color = vec4(0.62, 0.58, 0.52, 1.0);
uniform vec4 rock_dark_color : source_color = vec4(0.50, 0.46, 0.43, 1.0);
uniform vec4 sand_color : source_color = vec4(0.84, 0.77, 0.58, 1.0);
uniform float rock_threshold : hint_range(0.0, 1.0) = 0.74;
uniform float strata_height = 3.2;
uniform float sand_height = 4.0;
uniform vec3 lake = vec3(-150.0, 80.0, 75.0);  // xz center, radius: sand ring
uniform float lake_surface = 68.0;

varying vec3 world_pos;
varying float skirt;  // 1 on LOD-seam skirts (vertex color R = 0)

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
	skirt = 1.0 - COLOR.r;
}

void fragment() {
	vec3 fn = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	if (dot(fn, CAMERA_POSITION_WORLD - world_pos) < 0.0) {
		fn = -fn;
	}
	if (skirt > 0.001) {  // any interpolated value: only skirt triangles touch skirt verts
		fn = vec3(0.0, 1.0, 0.0);  // seams read as the ground they hang from, not as rock walls
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(fn, 0.0)).xyz);

	float n1 = vnoise(world_pos.xz * 0.035);
	float n2 = vnoise(world_pos.xz * 0.21 + 17.0);
	vec3 grass = mix(grass_color.rgb, grass_dry_color.rgb, smoothstep(0.55, 0.75, n1));
	grass = mix(grass, grass_dark_color.rgb, step(0.78, n2) * 0.6);

	// irregular strata: wavy layer boundaries, random tone per layer (no zebra repetition)
	float warp = vnoise(world_pos.xz * 0.03) * 1.6 + vnoise(world_pos.xz * 0.11 + 5.0) * 0.4;
	float layer = floor(world_pos.y / strata_height + warp);
	float tone = hash(vec2(layer, 3.0));
	vec3 rock = mix(rock_color.rgb, rock_dark_color.rgb, smoothstep(0.35, 0.75, tone));
	rock *= 0.94 + 0.1 * hash(vec2(layer, 7.0));
	rock = mix(rock, rock * 0.86, step(0.82, vnoise(world_pos.xz * 0.4 + world_pos.y * 0.3)));

	float is_rock = smoothstep(rock_threshold + 0.02, rock_threshold - 0.02, fn.y);
	vec3 col = mix(grass, rock, is_rock);

	float sea_sand = 1.0 - smoothstep(sand_height - 0.5, sand_height + 0.5, world_pos.y + n2 * 1.2);
	float lake_d = length(world_pos.xz - lake.xy);
	float lake_sand = (1.0 - smoothstep(lake_surface + 0.6, lake_surface + 1.6, world_pos.y + n2)) * step(lake_d, lake.z + 25.0);
	col = mix(col, sand_color.rgb, max(sea_sand, lake_sand) * (1.0 - is_rock * 0.7));

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
