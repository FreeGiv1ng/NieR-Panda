extends Node3D

# Discontinuous inspection excerpts. No phase transition or attack is scheduled by the model.
const Scan := preload("res://scenes/visual_tests/p2_e/boss/scan.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const Y := preload("res://assets/projectiles/p2_c/y.tscn")
const N := preload("res://assets/projectiles/p2_c/n.tscn")
const White := preload("res://assets/projectiles/p2_c/player.tscn")
const Body := preload("res://assets/projectiles/p2_c/shot_sphere.tres")
const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
const Cards := preload("res://scenes/visual_tests/p2_e/composition/cards.gd")
const THIRD := 3.20
const LOCK_TARGET := Vector3(7.50, 0, 6.50)
const START := Vector3(0, 0, 10)
const ENEMY_SPEED := 5.0
const WHITE_SPEED := 16.0
var duration := 6.15
var cue_times := [0.0, 0.90, 1.48, 2.53, THIRD, THIRD + Scan.LOCK, THIRD + 1.50, THIRD + 1.82]
var cue_titles := ["I · 混合环弹", "II · 待部署", "II · 保护来源有效", "II · 已解保",
		"III · 三香蓄力", "III · 锁定路径", "III · 首轮发射", "III · 末轮发射"]
var boss: Node3D
var player: Node3D
var source: Node3D
var peripheral: Node3D
var scan := Scan.new()
var transfer := Fragments.new()
var phase_pose := -1
var ring: Array[Node3D] = []
var remnants: Array[Dictionary] = []
var white: Node3D
var muzzle_lead: float
var flight_y: float

func configure(_key: String, space) -> void:
	boss = space.actors["Boss"]
	player = space.actors["CLEANER"]
	source = space.add_actor("S-V02", "S-V02", Cards.BOSS_SOURCES[0])
	peripheral = space.add_actor("G1-N04", "N04", Cards.SPAWNS["B"]["G1"])
	add_child(transfer)
	transfer.configure(&"transfer", 12, Color("#65696a"), Color("#8ca7b4"), 0.17, 0.14, 193)
	add_child(scan)
	scan.configure(boss)
	var launch: Marker3D = boss.get_node("Reference/LaunchPlane")
	muzzle_lead = float(launch.get_meta("preview_muzzle_lead"))
	flight_y = launch.global_position.y
	for i in 20:
		ring.append(_shot(Y if i % 2 == 0 else N))
	# Only instantiate B03 remnants still inside the XL field at phase time 5.5.
	# Earlier straight trajectories are already beyond a wall and cannot return.
	for volley in 10:
		var birth := 0.8 + 0.3 * volley
		for arm in 4:
			var dir := Vector2.DOWN.rotated(deg_to_rad(45.0 * (birth - 0.8) + 90.0 * arm))
			if _inside(_trajectory(dir, 5.5 - birth)):
				remnants.append({"birth": birth, "arm": arm, "dir": dir, "shot": _shot(Y if arm % 2 == 0 else N)})
	white = _shot(White)
	sample_at(0.0)

func _shot(scene: PackedScene) -> Node3D:
	var shot: Node3D = scene.instantiate()
	add_child(shot)
	return shot

func _trajectory(direction: Vector2, age: float) -> Vector2:
	return Vector2(boss.position.x, boss.position.z) + direction * (muzzle_lead + ENEMY_SPEED * age)

func _inside(p: Vector2) -> bool:
	var limit := Vector2(Profiles.SIZES[3]) * 0.5 - Vector2.ONE * Body.radius
	return absf(p.x) <= limit.x and absf(p.y) <= limit.y

func sample_at(seconds: float) -> void:
	var t := clampf(seconds, 0, duration)
	var state := 4
	if t < 0.90:
		state = 0
	elif t < 1.48:
		state = 1
	elif t < 2.53:
		state = 2
	elif t < THIRD:
		state = 3
	if state != phase_pose:
		scan.reset_preview()
		boss.call("set_visual_state", state)
		phase_pose = state
	source.visible = state == 2
	peripheral.visible = state == 2 or state == 3
	if peripheral.visible:
		var start: Vector2 = Cards.SPAWNS.B.G1
		var heading := start.direction_to(Vector2(START.x, START.z))
		var pos := start + heading * (t - 1.48) * 1.25
		peripheral.position = Vector3(pos.x, 0, pos.y)
		peripheral.look_at(START)
	if source.visible:
		var progress := fposmod(t - 1.48 + 0.13, 0.80) / 0.63
		transfer.sample(progress, source.global_position + Vector3.UP * 0.43,
				boss.get_node("Reference/HitRegion").global_position)
	else:
		transfer.sample(1.0, Vector3.ZERO, Vector3.ZERO)
	# Decimal cue times are also sought directly from the keyboard.
	var elapsed := roundi((t - THIRD) * 1000000.0) / 1000000.0
	player.position = START
	if state == 4:
		# The Phase III excerpt starts with the player at a different sampled
		# stand, over the gray-blue hazard. Subsequent movement never retargets B05.
		player.position = LOCK_TARGET + Vector3.RIGHT * minf(maxf(elapsed - Scan.LOCK, 0.0) * 2.25, 3.4)
		if elapsed >= Scan.LOCK and (not scan.locked or elapsed < scan.last_time):
			scan.reset_preview()
			scan.sample(Scan.LOCK, LOCK_TARGET)
		scan.sample(elapsed, player.global_position)
	for i in ring.size():
		var direction := Vector2.DOWN.rotated(i * TAU / ring.size())
		var p := _trajectory(direction, 0.36 + t)
		ring[i].visible = state == 0 and _inside(p)
		ring[i].position = Vector3(p.x, flight_y, p.y)
	for remnant in remnants:
		var p := _trajectory(remnant.dir, 5.5 + elapsed - float(remnant.birth))
		remnant.shot.visible = state == 4 and _inside(p)
		remnant.shot.position = Vector3(p.x, flight_y, p.y)
	# A single illustrative player shot per excerpt; source is sampled at its
	# actual release and the direction stays fixed during flight.
	var white_age := elapsed - 0.08 if state == 4 else t - 0.04
	var from := LOCK_TARGET if state == 4 else START
	var dir := Vector2(-0.45, -1.0).normalized()
	player.rotation.y = atan2(-dir.x, -dir.y) if state in [0, 4] else 0.0
	var white_position := Vector2(from.x, from.z) + dir * (0.64 + WHITE_SPEED * white_age)
	white.position = Vector3(white_position.x, flight_y, white_position.y)
	white.rotation.y = atan2(-dir.x, -dir.y)
	white.visible = (state == 0 or state == 4) and white_age >= 0.0 and _inside(white_position)
