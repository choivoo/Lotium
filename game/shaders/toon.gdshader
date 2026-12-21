// Lotium cel shader for static and skinned props. Outlines come from the screen-space pass.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

#include "res://shaders/include/toon_lighting.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest, hint_default_white;

void fragment() {
	ALBEDO = albedo.rgb * texture(albedo_texture, UV).rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
