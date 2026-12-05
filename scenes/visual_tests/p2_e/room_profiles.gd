extends RefCounted

const ROOM := preload("res://scenes/visual_tests/p2_b/room.tscn")
const NAMES := ["S", "M", "L", "XL"]
const SIZES := [Vector2i(15, 13), Vector2i(21, 17), Vector2i(25, 21), Vector2i(29, 25)]


static func create(index: int) -> Node3D:
	var room = ROOM.instantiate()
	var size: Vector2i = SIZES[index]
	# The P2-B scene builds its unit walls, floor, thresholds and decks in _ready.
	# Fit the camera before insertion, using the complete floor plus both aprons.
	var depth_ratio: float = (size.y + 4.0) / (room.clear_rows + 4.0)
	room.clear_columns = size.x
	room.clear_rows = size.y
	var camera: Camera3D = room.get_node("Camera3D")
	camera.position *= depth_ratio
	return room


static func apply_camera(room: Node3D, reference_angle: bool) -> void:
	var camera: Camera3D = room.get_node("Camera3D")
	# Preserve the actual fitted transform, including the unmodified M camera.
	if not camera.has_meta("inspection_baseline"):
		camera.set_meta("inspection_baseline", camera.transform)
	var baseline: Transform3D = camera.get_meta("inspection_baseline")
	camera.transform = baseline
	if reference_angle:
		var back := baseline.basis.z
		var distance := baseline.origin.y / back.y
		var target := baseline.origin - back * distance
		camera.rotation_degrees.x = -60.0
		camera.position = target + camera.basis.z * distance
