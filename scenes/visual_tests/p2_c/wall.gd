extends Node

# Coordinates and distances are relative to the inner faces of the M room.
const PATHS := [
	"res://assets/models/p2_c/cleaner.tscn",
	"res://assets/projectiles/p2_c/player.tscn",
	"res://assets/projectiles/p2_c/y.tscn",
	"res://assets/projectiles/p2_c/n.tscn"
]
const LABELS := ["CLEANER", "Player", "Y", "N"]
const REGIONS := ["center", "far", "near", "left", "right", "far_left", "far_right",
	"near_left", "near_right", "far_gate", "near_gate"]
const SPEED := [6.0, 16.0, 5.0, 5.0]
const HEIGHT := [0.0, 0.58, 0.58, 0.58]
# Original centre distances for before/after comparison, including interpenetration.
const INSET := [0.43, 0.26, 0.20, 0.20]
var actors: Array[Node3D] = []
var selected := 0
var region_index := 2
var yaw := 0
var moving := false
var paused := false
var overview := true
var path_index := 0
var elapsed := 0.0


func _ready() -> void:
	for path in PATHS:
		var pack := load(path) as PackedScene
		if not pack:
			push_error("Missing P2-C runtime scene: " + path)
			set_process(false)
			set_process_unhandled_key_input(false)
			return
		var instance := pack.instantiate() as Node3D
		get_node("../Stage/Room").add_child(instance)
		actors.append(instance)
	show_overview(0.55)
	update_title.call_deferred()


func show_overview(inset: float) -> void:
	for i in actors.size():
		actors[i].show()
		actors[i].rotation.y = 0.0
		actors[i].position = Vector3(-6.0 + i * 3, HEIGHT[i], 8.5 - inset)


func place_one(index: int, point: Vector2, degrees: float) -> Node3D:
	for i in actors.size():
		actors[i].visible = i == index
	var actor := actors[index]
	actor.position = Vector3(point.x, HEIGHT[index], point.y)
	actor.rotation.y = deg_to_rad(degrees)
	return actor


func spot(region: String, inset: float) -> Vector2:
	match region:
		"far": return Vector2(3, -8.5 + inset)
		"near": return Vector2(3, 8.5 - inset)
		"left": return Vector2(-10.5 + inset, 0)
		"right": return Vector2(10.5 - inset, 0)
		"far_left": return Vector2(-10.5 + inset, -8.5 + inset)
		"far_right": return Vector2(10.5 - inset, -8.5 + inset)
		"near_left": return Vector2(-10.5 + inset, 8.5 - inset)
		"near_right": return Vector2(10.5 - inset, 8.5 - inset)
		"far_gate": return Vector2(0, -8.5 + inset)
		"near_gate": return Vector2(0, 8.5 - inset)
	return Vector2.ZERO


# Constant speed, closed excursion, no physics or collision response.
func place_motion(index: int, track: int, seconds: float) -> Node3D:
	var distance: float = seconds * SPEED[index]
	if track == 0:
		# Centre crosses both jambs while moving parallel to the near gate.
		var along := pingpong(distance, 6.0)
		return place_one(index, Vector2(-3.0 + along, 8.5 - INSET[index]), -90 if fmod(distance, 12.0) < 6.0 else 90)
	var travel := 1.0 - float(INSET[index])
	var towards := fmod(distance, 2.0 * travel) < travel
	return place_one(index, Vector2(3.0, 7.5 + pingpong(distance, travel)), 180 if towards else 0)


func _process(delta: float) -> void:
	if moving and not paused:
		elapsed += delta
		place_motion(selected, path_index, elapsed)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_TAB:
			get_tree().change_scene_to_file("res://scenes/visual_tests/p2_c/inspection.tscn")
			return
		KEY_0:
			moving = false
			overview = true
			show_overview(0.55)
			update_title()
			return
		KEY_1, KEY_2, KEY_3, KEY_4:
			selected = event.keycode - KEY_1
		KEY_W:
			moving = not moving
			elapsed = 0.0
		KEY_LEFT, KEY_RIGHT:
			var step := 1 if event.keycode == KEY_RIGHT else -1
			if moving:
				path_index = posmod(path_index + step, 2)
				elapsed = 0.0
			else:
				region_index = posmod(region_index + step, REGIONS.size())
		KEY_R:
			yaw = posmod(yaw + 45, 360)
		KEY_SPACE:
			paused = not paused
		_: return
	overview = false
	if moving:
		place_motion(selected, path_index, elapsed)
	else:
		place_one(selected, spot(REGIONS[region_index], INSET[selected]), yaw)
	update_title()


func update_title() -> void:
	var state: String = REGIONS[region_index]
	if moving:
		state = "parallel" if path_index == 0 else "approach / depart"
		if paused:
			state += " (paused)"
	if overview:
		state = "four assets at 0.55"
	else:
		state = LABELS[selected] + " | " + state
	get_window().title = "NieR:Panda | P2-C wall | " + state
