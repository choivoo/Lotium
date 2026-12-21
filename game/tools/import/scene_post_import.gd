@tool
extends EditorScenePostImport
## Project-wide glTF post-import (wired via [importer_defaults] in project.godot).
## Material naming convention (see blender-asset-pipeline skill):
##   M_Toon_<Name>    -> res://shaders/toon.gdshader
##   M_Foliage_<Name> -> res://shaders/foliage.gdshader
##   M_Terrain_<Name> -> res://shaders/terrain.gdshader
## One cached ShaderMaterial per Blender material name lives in assets/materials/generated/,
## refreshed on every import so palette edits in Blender propagate.

const TOON_SHADER_PATH: String = "res://shaders/toon.gdshader"
const FOLIAGE_SHADER_PATH: String = "res://shaders/foliage.gdshader"
const TERRAIN_SHADER_PATH: String = "res://shaders/terrain.gdshader"
const MATERIAL_DIR: String = "res://assets/materials/generated/"


func _post_import(scene: Node) -> Object:
	var count: int = _process_node(scene)
	print("[import] %s: %d surfaces mapped" % [get_source_file(), count])
	return scene


func _process_node(node: Node) -> int:
	var count: int = 0
	if node is MeshInstance3D:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh != null:
			for i: int in mesh.get_surface_count():
				var replacement: Material = _convert(mesh.surface_get_material(i))
				if replacement != null:
					mesh.surface_set_material(i, replacement)
					count += 1
	for child: Node in node.get_children():
		count += _process_node(child)
	return count


func _convert(source: Material) -> Material:
	if source == null:
		return null
	var mat_name: String = source.resource_name
	var shader_path: String
	if mat_name.begins_with("M_Toon_"):
		shader_path = TOON_SHADER_PATH
	elif mat_name.begins_with("M_Foliage_"):
		shader_path = FOLIAGE_SHADER_PATH
	elif mat_name.begins_with("M_Terrain_"):
		shader_path = TERRAIN_SHADER_PATH
	else:
		push_warning("[import] material '%s' in %s does not follow M_Toon_/M_Foliage_/M_Terrain_ naming" % [mat_name, get_source_file()])
		return null
	var path: String = MATERIAL_DIR + mat_name.to_snake_case() + ".tres"
	var mat: ShaderMaterial = null
	if ResourceLoader.exists(path):
		mat = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
	mat.resource_name = mat_name
	mat.shader = load(shader_path) as Shader
	if source is BaseMaterial3D:
		mat.set_shader_parameter("albedo", (source as BaseMaterial3D).albedo_color)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MATERIAL_DIR))
	ResourceSaver.save(mat, path)
	mat.take_over_path(path)
	# Register the new file's UID now so the imported scene references it without UID warnings.
	var uid: int = ResourceLoader.get_resource_uid(path)
	if uid != ResourceUID.INVALID_ID and not ResourceUID.has_id(uid):
		ResourceUID.add_id(uid, path)
	return mat
