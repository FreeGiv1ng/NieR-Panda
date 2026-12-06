extends Node3D

# Each entry describes one finite display track. No collisions or runtime
# attack scheduler: the same external sample always returns the same pose.
const SHOTS := {"Y": preload("res://assets/projectiles/p2_c/y.tscn"),
	"N": preload("res://assets/projectiles/p2_c/n.tscn"),
	"W": preload("res://assets/projectiles/p2_c/player.tscn")}
const HEIGHT := 0.58
var tracks: Array[Dictionary] = []
var half_extent := Vector2.ZERO


func line(kind: String, origin: Vector2, direction: Vector2, born: float, lifetime: float,
		emitter: String, speed: float = 5.0) -> void:
	var actor: Node3D = SHOTS[kind].instantiate()
	var unit := direction.normalized()
	actor.rotation.y = atan2(-unit.x, -unit.y)
	actor.hide()
	add_child(actor)
	tracks.append({"kind":kind, "origin":origin, "velocity":unit * speed, "born":born,
		"end":born + lifetime, "actor":actor, "emitter":emitter})


func burst(id: String, origin: Vector2, at: float, count: int, angle: float, mixed: bool) -> void:
	for i in count:
		var direction := Vector2.from_angle(angle + TAU * i / count)
		line("N" if mixed and i % 2 == 1 else "Y", origin + 0.76 * direction,
			direction, at, 1.85, id)


func sample_at(t: float) -> void:
	for track: Dictionary in tracks:
		var actor: Node3D = track.actor
		var pos: Vector2 = track.origin + track.velocity * (t - float(track.born))
		actor.position = Vector3(pos.x, HEIGHT, pos.y)
		actor.visible = t >= track.born and t < track.end and absf(pos.x) < half_extent.x and absf(pos.y) < half_extent.y
