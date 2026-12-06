extends RefCounted

const RoomSpec := preload("res://scripts/world/room_spec.gd")
const RoomShell := preload("res://scripts/world/room_shell.gd")
const ROOM := preload("res://scenes/world/world_room.tscn")


static func create(spec: RoomSpec) -> Node3D:
	if spec == null or not spec.is_valid():
		return null

	# Copy spatial values before insertion; the built room owns no mutable spec.
	var room: RoomShell = ROOM.instantiate()
	var size := spec.clear_size()
	room.clear_columns = size.x
	room.clear_rows = size.y
	room.entry_connected = spec.has_entry()
	room.exit_connected = spec.has_exit()
	room.block_movement = true
	var camera := room.get_node("Camera3D") as Camera3D
	camera.position *= (size.y + 4.0) / 21.0
	room.get_node("Cleaner").position = spec.start_position()
	return room
