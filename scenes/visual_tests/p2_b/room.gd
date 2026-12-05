extends Node3D

const BLOCK_SOURCE := preload("res://assets/models/visual_tests/p2_a/cube.glb")
const GATE_SHADER := preload("res://scenes/visual_tests/p2_b/materials/gate.gdshader")

@export_range(3, 41, 2) var clear_columns: int = 21
@export_range(3, 41, 2) var clear_rows: int = 17
@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	var field := PlaneMesh.new()
	field.size = Vector2(clear_columns, clear_rows)
	$Floor.mesh = field
	_build_ring()
	_build_surround()
	_build_probes()


func set_gates_open(open: bool) -> void:
	$Gates.visible = not open


func set_diagnostics(enabled: bool) -> void:
	$Diagnostics.visible = enabled


func _build_ring() -> void:
	# P2-A 的网格以底面中心为原点。只复用有 0.02 几何倒角的网格。
	var source := BLOCK_SOURCE.instantiate()
	var block_mesh := (source.find_child("Cube_Bevel", true, false) as MeshInstance3D).mesh
	source.free()
	var wall := _matte(Color("#edece7"), 0.67, 0.24)
	var gate := ShaderMaterial.new()
	gate.shader = GATE_SHADER
	var end_x := floori(clear_columns * 0.5) + 1
	var end_z := floori(clear_rows * 0.5) + 1
	for z in range(-end_z, end_z + 1):
		for x in range(-end_x, end_x + 1):
			if absi(x) != end_x and absi(z) != end_z:
				continue
			var is_gate := absi(z) == end_z and absi(x) <= 1
			var block := MeshInstance3D.new()
			block.name = "Cell_%d_%d" % [x, z]
			block.position = Vector3(x, 0, z)
			block.mesh = block_mesh
			block.material_override = gate if is_gate else wall
			($Gates if is_gate else $Walls).add_child(block)


func _build_surround() -> void:
	var underlay := _matte(Color("#767670"), 0.84)
	var strata := _matte(Color("#8c8d85"), 0.88)
	var recess := _matte(Color("#63665f"), 0.9)
	var foundation := _matte(Color("#999b92"), 0.94)
	var outer_size := Vector2(clear_columns + 2, clear_rows + 2)
	_box($Surround, "UpperDeck", Vector3(0, -0.17, 0), Vector3(outer_size.x, 0.30, outer_size.y), underlay)
	_box($Surround, "DeckFoot", Vector3(0, -0.48, 0), Vector3(outer_size.x - 0.35, 0.32, outer_size.y - 0.35), recess)
	for side in [-1, 1]:
		# 两格长的小段包含一格门槛，只展示开放后的连续宽度。
		var apron_z: float = side * (clear_rows * 0.5 + 1.0)
		var apron := PlaneMesh.new()
		apron.size = Vector2(3, 2)
		var tile := MeshInstance3D.new()
		tile.name = "EntryThreshold" if side == 1 else "ExitThreshold"
		tile.mesh = apron
		tile.position.z = apron_z
		tile.material_override = $Floor.material_override
		$Surround.add_child(tile)
		_box($Surround, "ApproachPlinth%d" % side, Vector3(0, -0.23, apron_z), Vector3(3, 0.44, 2), underlay)
	_box($Surround, "LowerField", Vector3(0, -5.0, 0), Vector3(140, 0.4, 140), foundation)

	# 三组场外结构。侧翼构件落在下层平面上，与上层战场留出可见空隙。
	var left := -outer_size.x * 0.5 - 4.2
	_box($Surround, "WestSpine", Vector3(left, -3.3, -3.7), Vector3(2.5, 3, 6.2), strata)
	_box($Surround, "WestLeafA", Vector3(left - 1.85, -3.67, -2.8), Vector3(0.92, 2.26, 5.8), strata)
	_box($Surround, "WestLeafB", Vector3(left - 3.08, -4.0, -1.9), Vector3(0.94, 1.6, 5.4), strata)
	var right := outer_size.x * 0.5 + 3.7
	_box($Surround, "EastBase", Vector3(right + 1, -4.1, 1.3), Vector3(4, 1.4, 7.2), strata)
	_box($Surround, "EastSlab", Vector3(right + 1.2, -2.95, 0.4), Vector3(3, 0.9, 5.2), strata)
	_box($Surround, "EastRib", Vector3(right + 2.9, -2.5, 1.3), Vector3(0.33, 1.8, 7.2), recess)
	_box($Surround, "FarArray", Vector3(8.2, -3.8, -outer_size.y * 0.5 - 7.3), Vector3(8, 2, 1.8), strata)
	_box($Surround, "FarArraySplit", Vector3(13.0, -4.1, -outer_size.y * 0.5 - 7.3), Vector3(1.35, 1.4, 1.8), strata)


func _build_probes() -> void:
	var ink := _matte(Color("#345256"), 0.82)
	var x_edge := floori(clear_columns * 0.5)
	var z_edge := floori(clear_rows * 0.5)
	# 0.80×0.24×0.80 量块作近一格低目标对照。
	for x in [-x_edge, 0, x_edge]:
		for z in [-z_edge, 0, z_edge]:
			_box($Diagnostics, "Gauge_%d_%d" % [x, z], Vector3(x, 0.12, z), Vector3(0.8, 0.24, 0.8), ink)
	# 两枚同尺寸贴地薄片测相机侧墙后盲区。中心离墙分别为 0.14、0.55 格。
	_box($Diagnostics, "LipProbe", Vector3(4, 0.045, z_edge + 0.36), Vector3(0.2, 0.09, 0.2), ink)
	_box($Diagnostics, "InsetProbe", Vector3(5, 0.045, z_edge - 0.05), Vector3(0.2, 0.09, 0.2), ink)


func _matte(color: Color, roughness: float, specular: float = 0.16) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic_specular = specular
	return material


func _box(parent: Node3D, label: String, center: Vector3, size: Vector3, material: Material) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.position = center
	instance.mesh = shape
	instance.material_override = material
	parent.add_child(instance)
