extends Node3D

# All seven instances use the archived runtime scenes, at their authored scale.
const ASSETS := [
	preload("res://assets/models/p2_c/cleaner.tscn"),
	preload("res://assets/models/p2_c/block_black.tscn"),
	preload("res://assets/models/p2_c/cylinder.tscn"),
	preload("res://assets/models/p2_c/sphere.tscn"),
	preload("res://assets/projectiles/p2_c/player.tscn"),
	preload("res://assets/projectiles/p2_c/y.tscn"),
	preload("res://assets/projectiles/p2_c/n.tscn")
]
const LABELS := ["CLEANER", "Block", "Cylinder", "Sphere", "Player", "Y", "N"]
const REGIONS := ["center", "far", "near", "left", "right",
	"far_left", "far_right", "near_left", "near_right"]
# Historical diagnostic root insets for CLEANER and projectiles. For the other
# three use the authored model's greatest horizontal half-extent at yaw zero.
const INSETS := [0.43, 0.625, 0.5, 0.59, 0.26, 0.20, 0.20]
const FLIGHT_Y := 0.58
const FIRST_ROUND := 4
# Fixed cell distances allow the central group to be compared at every room size.
const OVERVIEW := [Vector2(-2, 2.5), Vector2(-4, -2.8), Vector2(4, 1.6),
	Vector2(1, -3.6), Vector2(-1.05, 0.8), Vector2(1.0, -0.5), Vector2(2.4, -0.5)]
const MOTION_MODELS := [Vector2(-4.8, 0.35), Vector2(4.8, 0.35), Vector2(-3.3, -2.7), Vector2(3.3, -2.7)]
const MOTION_PERIOD := 1.6
const OVERVIEW_YAW := [-28, 155, 0, 0, -28, 0, 0]

var actors: Array[Node3D] = []
var cleaner_inset := 0.43


func _ready() -> void:
	for asset: PackedScene in ASSETS:
		var actor := asset.instantiate() as Node3D
		add_child(actor)
		actors.append(actor)


func region_point(region: String, half: Vector2, inset: float) -> Vector2:
	var edge := half - Vector2.ONE * inset
	match region:
		"far": return Vector2(3, -edge.y)
		"near": return Vector2(3, edge.y)
		"left": return Vector2(-edge.x, 0)
		"right": return Vector2(edge.x, 0)
		"far_left": return Vector2(-edge.x, -edge.y)
		"far_right": return Vector2(edge.x, -edge.y)
		"near_left": return Vector2(-edge.x, edge.y)
		"near_right": return Vector2(edge.x, edge.y)
	return Vector2.ZERO


func arrange(dims: Vector2i, layout: int, offset: int, yaw: float) -> void:
	var half := Vector2(dims) * 0.5
	for i in actors.size():
		var point: Vector2 = OVERVIEW[i]
		var angle := yaw
		var inset: float = cleaner_inset if i == 0 else INSETS[i]
		match layout:
			0:
				angle += OVERVIEW_YAW[i]
			1:
				point = Vector2((i - 3) * (dims.x - 3.0) / 7.0, half.y - inset)
			2:
				point = region_point(REGIONS[(offset + i) % REGIONS.size()], half, inset)
			3:
				if i < FIRST_ROUND:
					point = MOTION_MODELS[i]
		actors[i].position = Vector3(point.x, FLIGHT_Y if i >= FIRST_ROUND else 0.0, point.y)
		actors[i].rotation_degrees.y = angle

# All three centre paths have a complete 1.6 s cycle, with instantaneous
# reversals at the endpoints. No physics, hits or firing events are involved.
func set_motion_time(seconds: float) -> void:
	var forward := fposmod(seconds, MOTION_PERIOD) < MOTION_PERIOD * 0.5
	for i in range(FIRST_ROUND, actors.size()):
		var speed := 16.0 if i == FIRST_ROUND else 5.0
		var run_length := speed * MOTION_PERIOD * 0.5
		var x := pingpong(seconds * speed, run_length) - run_length * 0.5
		var z := 1.7 if i == FIRST_ROUND else -0.85
		# Keep the original 1.40-unit centre spacing across projectile revisions.
		if i > FIRST_ROUND:
			x += -0.70 if i == FIRST_ROUND + 1 else 0.70
		actors[i].position = Vector3(x, FLIGHT_Y, z)
		actors[i].rotation_degrees.y = -90.0 if forward else 90.0
