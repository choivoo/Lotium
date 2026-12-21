class_name PostOutline
extends MeshInstance3D
## Full-screen outline pass. Add as a child of any Camera3D (or let WorldEnvironmentRig spawn it).

const OUTLINE_SHADER: Shader = preload("res://shaders/post_outline.gdshader")


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.flip_faces = true
	mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	mat.render_priority = -128  # first in the transparent pass (see shader header)
	material_override = mat
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
