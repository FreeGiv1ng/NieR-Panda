extends Node3D

const GRID_MASK := preload("res://assets/effects/p2_d/grid_mask.gd")
const CRITICAL_SHADER := preload("res://assets/boss/critical_surface.gdshader")
const LAYERS := {
	&"core": "CoreParts", &"mask": "MaskParts", &"ears": "EarParts",
	&"claws": "ClawParts", &"incense": "IncenseParts",
}

var visual_state := 0
var _core: MeshInstance3D
var _protected: StandardMaterial3D
var _critical := ShaderMaterial.new()
var _tips: Array[MeshInstance3D] = []
var _tip_materials: Array[StandardMaterial3D] = []
var _masks := {}


func _ready() -> void:
	_core = $Model.find_child("Core", true, false)
	var carbon := _core.get_active_material(0) as StandardMaterial3D
	_protected = carbon.duplicate()
	_protected.albedo_color = Color("#deddd5")
	_critical.shader = CRITICAL_SHADER
	_critical.set_shader_parameter("carbon", carbon.albedo_color)
	_critical.set_shader_parameter("base_roughness", carbon.roughness)
	_critical.set_shader_parameter("base_metallic", carbon.metallic)
	for i in 3:
		var part: MeshInstance3D = $Model.find_child("Tip%d" % i, true, false)
		var material: StandardMaterial3D = part.get_active_material(0).duplicate()
		material.emission = Color("#ffbd72")
		part.material_override = material
		_tips.append(part)
		_tip_materials.append(material)
	set_visual_state(visual_state)


# Test views supply these poses directly. A pose has no health or attack logic.
func set_visual_state(state: int) -> void:
	visual_state = clampi(state, 0, 4)
	if _core == null:
		return
	for mask in _masks.values():
		mask.restore()
	_masks.clear()
	var white := visual_state == 1 or visual_state == 2
	$ProtectionGrid.visible = white
	if white:
		_core.material_override = _protected
	elif visual_state == 4:
		_core.material_override = _critical
	else:
		_core.material_override = null


func set_tip_charge(index: int, amount: float) -> void:
	if index < 0 or index >= _tip_materials.size():
		return
	var material := _tip_materials[index]
	var intensity := clampf(amount, 0.0, 1.0)
	material.emission_enabled = intensity > 0.0
	material.emission_energy_multiplier = intensity * 3.5


func get_tip_world(index: int) -> Vector3:
	var tip := _tips[index]
	return tip.to_global(tip.get_aabb().get_center())


# Explicit part selection for the later victory reveal. Returning a layer to zero
# restores its exact material overrides. The preview uses the ordinary black body.
func set_layer_dissolve(layer: StringName, progress: float) -> void:
	if not LAYERS.has(layer):
		return
	if progress <= 0:
		if _masks.has(layer):
			_masks[layer].restore()
			_masks.erase(layer)
			if layer == &"core" and visual_state == 4:
				_core.material_override = _critical
		return
	if not _masks.has(layer):
		var mask := GRID_MASK.new()
		# Dissolve samples the black PBR body after the critical surface clears.
		if layer == &"core" and _core.material_override == _critical:
			_core.material_override = null
		mask.bind($Model.find_child(LAYERS[layer], true, false))
		_masks[layer] = mask
	_masks[layer].set_progress(progress)
