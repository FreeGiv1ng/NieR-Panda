extends "res://scenes/visual_tests/p2_b/inspection.gd"

# A finite visual fixture. Each clip resets the same centres after 1.2 s.
const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
const Y := preload("res://assets/projectiles/p2_c/y.tscn")
const N := preload("res://assets/projectiles/p2_c/n.tscn")
const PLAYER := preload("res://assets/projectiles/p2_c/player.tscn")
const SPHERE := preload("res://assets/models/p2_c/sphere.tscn")
const CYLINDER := preload("res://assets/models/p2_c/cylinder.tscn")
const BLOCK := preload("res://assets/models/p2_c/block_black.tscn")
const CLEANER := preload("res://assets/models/p2_c/cleaner.tscn")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const PERIOD := 1.2
const FLIGHT := 0.58
const FAN_ORIGIN := Vector2(-1.5, -4.5)
const RING_ORIGIN := Vector2(6.0, 0.2)
const LINE_ORIGIN := Vector2(-8.5, -5.0)

var rounds: Array[Node3D] = []
var starts: Array[Vector2] = []
var velocities: Array[Vector2] = []
var link := Fragments.new()
var clock := 0.0
var playing := true


func _ready() -> void:
	super._ready()
	stage.remove_child(room)
	room.free()
	room = Profiles.create(3)
	room.name = "Room"
	stage.add_child(room)
	get_window().title = "NieR:Panda | E.1-R1 | XL mixed | Space · Pause"
	place_model(CLEANER, Vector2(-11.8, 3))
	place_model(BLOCK, LINE_ORIGIN)
	place_model(CYLINDER, FAN_ORIGIN)
	place_model(SPHERE, RING_ORIGIN)
	var aimed := Vector2(0.35, 1).normalized()
	for i in 4:
		add_shot([Y, N][i % 2], LINE_ORIGIN + aimed * (1.20 + i * 1.25), aimed * 5.0)
	for i in 7:
		var direction := Vector2.DOWN.rotated(deg_to_rad((i - 3) * 12.0))
		add_shot([Y, N][i % 2], FAN_ORIGIN + direction * 1.05, direction * 5.0)
	for i in 10:
		var direction := Vector2.RIGHT.rotated(TAU * i / 10.0)
		add_shot([N, Y][i % 2], RING_ORIGIN + direction * 1.10, direction * 5.0)
	add_shot(PLAYER, Vector2(-11, 3), Vector2.RIGHT * 16.0)
	room.add_child(link)
	# P2-D standard link wave, with its original count, chip size, spread, tint and duration.
	var tint := Color("#9fb6c2")
	link.configure(&"transfer", 8, tint, tint.lightened(0.12), 0.088, 0.12, 193)
	sample(0.0)


func place_model(asset: PackedScene, point: Vector2) -> void:
	var model := asset.instantiate() as Node3D
	room.add_child(model)
	model.position = Vector3(point.x, 0, point.y)


func add_shot(asset: PackedScene, start: Vector2, velocity: Vector2) -> void:
	var shot := asset.instantiate() as Node3D
	room.add_child(shot)
	shot.rotation.y = atan2(-velocity.x, -velocity.y)
	rounds.append(shot)
	starts.append(start)
	velocities.append(velocity)


func sample(seconds: float) -> void:
	clock = fposmod(seconds, PERIOD)
	for i in rounds.size():
		var point := starts[i] + velocities[i] * clock
		rounds[i].position = Vector3(point.x, FLIGHT, point.y)
	var elapsed := clock - 0.10
	if elapsed < 0.0:
		link.hide()
	else:
		link.sample(elapsed / 0.63, Vector3(RING_ORIGIN.x, 0.43, RING_ORIGIN.y),
				Vector3(FAN_ORIGIN.x, 0.28, FAN_ORIGIN.y))


func _process(delta: float) -> void:
	if playing:
		sample(clock + delta)


func _input(event: InputEvent) -> void:
	super._input(event)
	if event is InputEventKey and event.keycode == KEY_SPACE and event.pressed and not event.echo and focused:
		playing = not playing
