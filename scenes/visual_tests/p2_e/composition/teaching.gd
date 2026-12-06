extends Node3D

const Shot := {"white":preload("res://assets/projectiles/p2_c/player.tscn"),
	"Y":preload("res://assets/projectiles/p2_c/y.tscn"), "N":preload("res://assets/projectiles/p2_c/n.tscn")}
const EXHIBITS := preload("res://scenes/visual_tests/p2_e/exhibits.gd")
var space
var tracks: Array[Dictionary] = []
var cue_times: Array
var cue_labels: Array
var duration: float

func configure(owner_space: Node) -> void:
	space = owner_space
	match space.key:
		"T1":
			cue_times = [0.0,0.57,0.78]
			cue_labels = ["房卡部署", "定向 Y", "白弹与 Y 同场"]
			duration = 1.5
			# Both samples end at first visible contact on the authored centreline.
			_fire("Y", Vector2(0,-2.25), Vector2.DOWN, 0.48, 0.375)
			_fire("white", Vector2(0,3.45), Vector2.UP, 0.66, 0.195)
		"T2":
			cue_times = [0.0,0.48,1.65,2.21]
			cue_labels = ["房卡部署", "整轮 Y 环", "整轮 N 环", "错时 N01 定向 Y"]
			duration = 2.85
			for i in 8:
				var direction := Vector2.DOWN.rotated(TAU * i / 8.0)
				for wave in [["Y",0.0], ["N",1.30]]:
					_fire(wave[0], Vector2(-2,-2) + direction * 0.54, direction, wave[1], 1.15)
			var aim := Vector2(-4,7).normalized()
			_fire("Y", Vector2(4,-3) + aim * 0.64, aim, 1.86, 1.0)
			_fire("white", Vector2(0,3.40), Vector2.UP, 1.96, 0.40)
		"R1":
			for i in 5:
				var angle := deg_to_rad(-30.0 + i * 15.0)
				var aim := Vector2(-1,7).normalized().rotated(angle)
				_fire("Y", Vector2(0,-1) + aim * 0.55, aim, 0.0, 1.65)
		"R2":
			cue_times = [0.0,0.75,1.60]
			cue_labels = ["正式部署 · 黑体白锥", "中央通带", "白弹接近白锥"]
			duration = 2.05
			var aim := Vector2(7,-12).normalized()
			space.cleaner.rotation.y = atan2(-aim.x,-aim.y)
			_fire("white", Vector2(-1,6) + aim * 0.55, aim, 0.84, (Vector2(7,-12).length()-1.30)/16.0)

func _fire(kind: String, origin: Vector2, direction: Vector2, start: float, life: float) -> void:
	var actor: Node3D = Shot[kind].instantiate()
	add_child(actor)
	actor.rotation.y = atan2(-direction.x,-direction.y)
	tracks.append({"actor":actor, "origin":origin, "dir":direction, "start":start, "life":life,
		"speed":16.0 if kind == "white" else 5.0})

func sample_at(t: float) -> void:
	for track in tracks:
		var age: float = t - track.start
		var point: Vector2 = track.origin + track.dir * track.speed * age
		var room_half := Vector2(space.room.clear_columns, space.room.clear_rows) * 0.5
		track.actor.visible = age > 0.0 and age < track.life and absf(point.x) < room_half.x - 0.45 and absf(point.y) < room_half.y - 0.45
		track.actor.position = Vector3(point.x, EXHIBITS.FLIGHT_Y, point.y)
	if space.key == "R1":
		# The three pulse centres really follow the preview player. Anchor processing
		# and ground links are replayed by the same E.4 timeline as the file states.
		var at := Vector2(-1,6)
		for i in space.events.PULSES.size():
			var interval: float = space.events.cue_times[i+1] - space.events.cue_times[i]
			var travel := clampf((t - space.events.cue_times[i]) / interval, 0.0, 1.0)
			at = at.lerp(space.events.PULSES[i], travel)
		space.cleaner.position = Vector3(at.x, 0.0, at.y)
