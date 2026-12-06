extends Node3D

# A continuous surface, measured from its four outer edges. Player indication
# follows the same inclusive rectangle, without an Area3D or energy accumulator.
const X_MIN := -6.0
const X_MAX := 6.0
const Z_MIN := 1.0
const Z_MAX := 7.0
var field := Node3D.new()
var receiver := Node3D.new()
var active := false
var receiving := false


func _ready() -> void:
	field.name = "ContinuousField"
	receiver.name = "ReceiverContacts"
	add_child(field)
	add_child(receiver)
	var fill := _ink(Color(0.24, 0.71, 0.59, 0.17))
	var trim := _ink(Color("#477f72"))
	var light := _ink(Color("#bde4d3"))
	_tile(field, "Fill", Vector3(12.0, 0.006, 6.0), Vector3(0, 0.012, 4), fill)
	for z in [Z_MIN, Z_MAX]:
		var sign_z := 1.0 if z < 4 else -1.0
		_tile(field, "RimZ", Vector3(12, 0.014, 0.066), Vector3(0, 0.022, z + sign_z * 0.033), trim)
		for x in [-5.6, -3.6, 0.0, 3.6, 5.6]:
			_tile(field, "Terminal", Vector3(0.34, 0.01, 0.11), Vector3(x, 0.033, z + 0.055 * sign_z), light)
	for x in [X_MIN, X_MAX]:
		_tile(field, "RimX", Vector3(0.066, 0.014, 6), Vector3(x - sign(x) * 0.033, 0.022, 4), trim)
	# Four contacts close around the recipient only while supply is active.
	for i in 4:
		var holder := Node3D.new()
		receiver.add_child(holder)
		holder.rotation.y = PI * (0.25 + i * 0.5)
		_tile(holder, "Contact", Vector3(0.24, 0.035, 0.10), Vector3(0, 0.04, 0.68), trim)
		_tile(holder, "Inlay", Vector3(0.13, 0.012, 0.05), Vector3(0, 0.067, 0.68), light)
	set_supply(false, Vector3.ZERO, 0.0)


func _ink(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.88
	m.metallic_specular = 0.14
	if color.a < 1:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _tile(parent: Node3D, label: String, extent: Vector3, at: Vector3, ink: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.name = label
	part.position = at
	part.material_override = ink
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part, true)


func set_supply(enabled: bool, player_center: Vector3, seconds: float) -> void:
	active = enabled
	receiving = active and player_center.x >= X_MIN and player_center.x <= X_MAX and player_center.z >= Z_MIN and player_center.z <= Z_MAX
	field.visible = enabled
	receiver.visible = receiving
	receiver.position = player_center
	var breath := 1.0 + 0.035 * sin(seconds * 3.0)
	receiver.scale = Vector3(breath, 1, breath)
