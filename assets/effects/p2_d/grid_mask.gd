extends RefCounted

const GRID := preload("res://assets/effects/p2_d/grid_mask.gdshader")
const GATE := preload("res://scenes/visual_tests/p2_b/materials/gate.gdshader")

var parts: Array[MeshInstance3D] = []
var originals: Array[Material] = []
var masked: Array[ShaderMaterial] = []
var visibility: Array[bool] = []
var progress := 0.0


# P2-B gate copies and P2-C parts each have one untextured material per mesh.
func bind(model: Node3D, world_space := false) -> void:
	restore()
	parts.clear()
	originals.clear()
	masked.clear()
	visibility.clear()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	var materials := {}
	for part: MeshInstance3D in meshes:
		if part.mesh == null or part.mesh.get_surface_count() != 1:
			continue
		var source := part.get_active_material(0)
		if not materials.has(source):
			materials[source] = _replacement(source, world_space)
		if materials[source] != null:
			parts.append(part)
			originals.append(part.material_override)
			masked.append(materials[source])
			visibility.append(part.visible)


func _replacement(source: Material, world_space: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GRID
	material.set_shader_parameter("world_grid", world_space)
	if source is BaseMaterial3D:
		material.set_shader_parameter("surface_color", source.albedo_color)
		material.set_shader_parameter("roughness", source.roughness)
		material.set_shader_parameter("metallic", source.metallic)
		material.set_shader_parameter("specular", source.metallic_specular)
	elif source is ShaderMaterial and source.shader == GATE:
		material.set_shader_parameter("gate_stripes", true)
		material.set_shader_parameter("roughness", 0.69)
		material.set_shader_parameter("specular", 0.22)
		for color in ["ceramic", "vermilion"]:
			var value = source.get_shader_parameter(color)
			if value != null:
				material.set_shader_parameter(color, value)
	else:
		push_error("P2-D mask requires a solid PBR part or P2-B gate")
		return null
	return material


func set_progress(value: float) -> void:
	progress = clampf(value, 0.0, 1.0)
	for i in parts.size():
		var part := parts[i]
		if not is_instance_valid(part):
			continue
		part.visible = visibility[i] and progress < 1.0
		part.material_override = originals[i] if progress == 0.0 else masked[i]
		part.set_instance_shader_parameter(&"fx_removed", progress if progress > 0.0 else null)


func restore() -> void:
	set_progress(0.0)
