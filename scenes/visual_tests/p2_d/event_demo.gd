extends Node3D
## All events are fixture signals. The parent owns the sample clock and playback.
const Mask := preload("res://assets/effects/p2_d/grid_mask.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const BLOCK := preload("res://assets/models/p2_c/block_black.tscn")
const SHIELD := preload("res://assets/models/p2_c/block_shield.tscn")
const CYLINDER := preload("res://assets/models/p2_c/cylinder.tscn")
const SPHERE := preload("res://assets/models/p2_c/sphere.tscn")
const PLAYER := preload("res://assets/projectiles/p2_c/player.tscn")
const Y := preload("res://assets/projectiles/p2_c/y.tscn")
const N := preload("res://assets/projectiles/p2_c/n.tscn")

const INK := Color("#26292c")
const GRAPHITE := Color("#65696a")
const WHITE := Color("#d4d5ce")
const AMBER := Color("#cf8a57")
const RED := Color("#a5554c")
const ICE := Color("#9fb6c2")
const FLIGHT := 0.58
const LEAD := 0.45

var room: Node3D
var scenario := 0
var variant := 0
var basic := false
var clock := 0.0
var actors: Dictionary = {}
var masks: Dictionary = {}
var clouds: Dictionary = {}
var gate_originals: Array[MeshInstance3D] = []
var gate_visibility: Array[bool] = []
var enemy_alive: Array[bool] = []
var gate_unlocked := false
var spawn_state := "idle"
var manual_spawn := ""
var transfer_drops := 0


func setup(test_room: Node3D) -> void:
	room = test_room


func clear() -> void:
	for i in gate_originals.size():
		if is_instance_valid(gate_originals[i]):
			gate_originals[i].visible = gate_visibility[i]
	gate_originals.clear()
	gate_visibility.clear()
	for mask in masks.values():
		mask.restore()
	masks.clear()
	actors.clear()
	clouds.clear()
	for node in get_children():
		node.free()
	enemy_alive.clear()
	gate_unlocked = false
	manual_spawn = ""
	spawn_state = "idle"
	transfer_drops = 0
	clock = 0.0
	scenario = 0


func select_case(id: int, next_variant: int = 0, basic_quality: bool = false) -> void:
	clear()
	scenario = id
	variant = next_variant
	basic = basic_quality
	match scenario:
		1:
			_enemy("death0", BLOCK, Vector3(-1.45, 0, 0.35))
			_enemy("death1", CYLINDER, Vector3(1.45, 0, -0.35))
		2:
			_round_pair("cancel", Y)
			_actor("wall", PLAYER, Vector3.ZERO, -90)
			_round_pair("pass", N)
		3:
			for x in range(-1, 2):
				var original := room.get_node("Gates/Cell_%d_-9" % x) as MeshInstance3D
				gate_originals.append(original)
				gate_visibility.append(original.visible)
				var copy := MeshInstance3D.new()
				copy.mesh = original.mesh
				copy.material_override = original.material_override
				copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(copy)
				copy.global_transform = original.global_transform
				var key := "gate%d" % (x + 1)
				actors[key] = copy
				_bind(key, true)
		5:
			_actor("spawn", CYLINDER, Vector3.ZERO)
			_bind("spawn")
			_build_bracket()
		6:
			_build_links(false)
		8:
			_enemy("death0", BLOCK, Vector3(-5.1, 0, -1.7))
			_enemy("death1", CYLINDER, Vector3(-2.7, 0, -3.0))
			_enemy("death2", BLOCK, Vector3(-0.8, 0, -2.2))
			_build_links(true)
			_actor("shield", SHIELD, Vector3(3.4, 0, 2.9), 140)
			for i in 3:
				_actor("lane%d" % i, [PLAYER, Y, N][i], Vector3.ZERO, -90)
			for i in 2:
				_round_pair("cancel%d" % i, Y)
				_actor("wall%d" % i, PLAYER, Vector3.ZERO, -90)
	sample(0.0)


func _actor(key: String, scene: PackedScene, point: Vector3, yaw := 0.0) -> Node3D:
	var actor := scene.instantiate() as Node3D
	actor.name = key
	add_child(actor)
	actor.position = point
	actor.rotation_degrees.y = yaw
	actors[key] = actor
	return actor


func _bind(key: String, world_space := false) -> void:
	var mask := Mask.new()
	mask.bind(actors[key], world_space)
	masks[key] = mask


func _enemy(key: String, scene: PackedScene, point: Vector3) -> void:
	_actor(key, scene, point, 145)
	_bind(key)
	enemy_alive.append(true)


func _round_pair(key: String, round_scene: PackedScene) -> void:
	_actor(key + "P", PLAYER, Vector3.ZERO, -90)
	_actor(key + "E", round_scene, Vector3.ZERO)


func duration() -> float:
	match scenario:
		1: return 1.50
		2: return 2.28
		3: return 1.25
		5: return 3.05
		6: return 2.35
		8: return 2.30
	return 1.0


func sample(seconds: float) -> void:
	var t := maxf(seconds, 0.0)
	if t < clock:
		# Rebuild the fixture when scrubbing backwards across a removal event.
		select_case(scenario, variant, basic)
	clock = t
	match scenario:
		1:
			_death(0, LEAD, t)
			_death(1, LEAD + 0.17, t)
		2:
			_pair("cancel", t, LEAD, Vector3(-2.0, FLIGHT, -1.35), false)
			_wall("wall", t, 1.05, -0.1)
			_pair("pass", t, 1.63, Vector3(0, FLIGHT, 1.8), true)
		3:
			_gate(t)
		5:
			_spawn(t)
		6:
			_links(t, false)
		8:
			for i in 3:
				_death(i, LEAD + i * 0.016, t)
				var speed := 16.0 if i == 0 else 5.0
				actors["lane%d" % i].position = Vector3(-8 + fposmod(speed * t, 16), FLIGHT, 0.65 + i * 0.63)
			_links(t, true)
			for i in 2:
				_pair("cancel%d" % i, t, LEAD + 0.04 * i, Vector3(-3.5 + i * 4.0, FLIGHT, 3.2 - i * 1.1), false)
				_wall("wall%d" % i, t, LEAD + i * 0.04, -2.5 + 3 * i)


func _cloud(key: String, kind: StringName, p: float, start: Vector3, end: Vector3,
		count: int, first: Color, second: Color, edge: float, spread: float) -> void:
	if p < 0.0 or p >= 1.0:
		if clouds.has(key):
			clouds[key].free()
			clouds.erase(key)
		return
	if not clouds.has(key):
		var field := Fragments.new()
		field.name = key + "Bits"
		add_child(field)
		field.configure(kind, count, first, second, edge, spread, key.hash())
		clouds[key] = field
	clouds[key].sample(p, start, end)


func _death(i: int, time: float, t: float) -> void:
	var key := "death%d" % i
	var p := (t - time) / 0.38
	var actor: Node3D = actors[key]
	enemy_alive[i] = t < time
	masks[key].set_progress(clampf(p, 0.0, 1.0))
	var center := actor.global_position + Vector3.UP * 0.38
	_cloud(key, &"dissolve", p, center, center, 14 if basic else 32, INK, GRAPHITE, 0.092, 0.80)


func _pair(key: String, t: float, contact_time: float, center: Vector3, passes: bool) -> void:
	var offset := t - contact_time
	var player: Node3D = actors[key + "P"]
	var enemy: Node3D = actors[key + "E"]
	# Two projectile noses meet at center. For the N pass the two centers cross.
	var gap := 0.0 if passes else 1.0
	player.position = center + Vector3.RIGHT * (clampf(offset, -0.39, 0.35) * 16.0 - 0.26 * gap)
	var radius: float = enemy.get_node("Body").mesh.radius
	enemy.position = center + Vector3.RIGHT * (clampf(-offset, -0.35, 0.39) * 5.0 + radius * gap)
	player.visible = offset >= -0.39 and (offset < 0 or (passes and offset < 0.35))
	enemy.visible = player.visible
	if not passes:
		_cloud(key, &"dissolve", offset / 0.16, center, center, 4 if basic else 7, WHITE, AMBER, 0.080, 0.51)


func _wall(key: String, t: float, impact: float, z: float) -> void:
	var front := Vector3(10.50, FLIGHT, z)
	var elapsed := t - impact
	actors[key].position = front + Vector3.RIGHT * (16.0 * clampf(elapsed, -0.38, 0.0) - 0.26)
	actors[key].visible = elapsed >= -0.38 and elapsed < 0.0
	var point := front - Vector3.RIGHT * 0.06
	_cloud(key, &"dissolve", elapsed / 0.12, point, point, 3 if basic else 5, GRAPHITE, WHITE, 0.074, 0.37)


func _gate(t: float) -> void:
	var p := (t - LEAD) / 0.30
	gate_unlocked = t >= LEAD
	for i in gate_originals.size():
		var key := "gate%d" % i
		var original := gate_originals[i]
		var copy: MeshInstance3D = actors[key]
		original.visible = gate_visibility[i] and not gate_unlocked
		# Instant gap in the material, then remove the residual samples at the jambs.
		masks[key].set_progress(clampf(0.57 + 0.43 * maxf(0.0, p), 0.0, 1.0))
		copy.visible = gate_unlocked and p < 1.0
		var center := original.global_position + Vector3.UP * 0.46
		_cloud(key, &"dissolve", p, center, center, 6 if basic else 12, WHITE, RED, 0.082, 0.84)


func _build_bracket() -> void:
	var bracket := Node3D.new()
	bracket.name = "SpawnBrackets"
	add_child(bracket)
	actors["bracket"] = bracket
	var bar := BoxMesh.new()
	bar.size = Vector3(0.32, 0.024, 0.054)
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("#525d61")
	ink.roughness = 0.86
	bar.material = ink
	for x in [-1, 1]:
		for z in [-1, 1]:
			for arm in 2:
				var piece := MeshInstance3D.new()
				piece.mesh = bar
				piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				bracket.add_child(piece)
				piece.position = Vector3(x * (0.60 if arm == 0 else 0.73), 0.022, z * (0.73 if arm == 0 else 0.60))
				piece.rotation.y = arm * PI / 2


func cancel_spawn() -> void:
	manual_spawn = "cancelled"
	if scenario == 5:
		_spawn(clock)


func set_spawn_active() -> void:
	manual_spawn = "active"
	if scenario == 5:
		_spawn(clock)


func _spawn(t: float) -> void:
	var point := Vector3(-0.9, 0, -0.45)
	var begin := LEAD
	var activation := 1.60
	var cancelled := false
	match posmod(variant, 3):
		1: # Revised target announced during telegraph; activation deliberately delayed.
			if t >= 0.90:
				point = Vector3(2.1, 0, -0.75)
				begin = 0.90
			activation = 2.35
		2: # First event cancelled; second event creates a separate spawn.
			cancelled = t >= 0.85 and t < 1.42
			if t >= 1.42:
				begin = 1.42
				point = Vector3(2.05, 0, 0.65)
			activation = 2.50
	spawn_state = "telegraph"
	if t < begin:
		spawn_state = "idle"
	elif cancelled:
		spawn_state = "cancelled"
	elif t >= activation:
		spawn_state = "active"
	if not manual_spawn.is_empty():
		spawn_state = manual_spawn
	var assembling := spawn_state == "telegraph"
	var active := spawn_state == "active"
	var model: Node3D = actors["spawn"]
	var bracket: Node3D = actors["bracket"]
	model.position = point
	bracket.position = point
	bracket.visible = assembling
	var p := (t - begin) / 0.78
	var remaining := 1.0 - 0.72 * smoothstep(0.09, 1.0, p)
	masks["spawn"].set_progress(0.0 if active else remaining)
	model.visible = active or assembling
	var target := model.global_position + Vector3.UP * 0.38
	_cloud("spawn", &"reconstruct", p if assembling else 1.0, target, target, 14 if basic else 32,
		INK, GRAPHITE, 0.091, 1.35)


func _build_links(combined: bool) -> void:
	var origin := Vector3(5.4, 0, -4.45) if combined else Vector3(-3.5, 0, -1.6)
	_actor("source", SPHERE, origin)
	for i in 3:
		var point: Vector3 = _target_position(i, 0.0, combined)
		_actor("target%d" % i, [BLOCK, CYLINDER, BLOCK][i], point, 150)


func _target_position(i: int, t: float, combined: bool) -> Vector3:
	var position_base: Vector3
	if combined:
		position_base = [Vector3(2.2, 0, -4.2), Vector3(7.7, 0, -1.9), Vector3(7.9, 0, -5.3)][i]
	else:
		position_base = [Vector3(1.1, 0, -3.4), Vector3(2, 0, 0.3), Vector3(-1.4, 0, 2.0)][i]
	if i == 1:
		position_base.z += 1.4 * sin(2.5 * t)
	return position_base


func _links(t: float, combined: bool) -> void:
	var source: Node3D = actors.get("source")
	if is_instance_valid(source) and t >= 1.65 and not combined:
		source.free()
		actors.erase("source")
		source = null
		transfer_drops += 1
	for i in 3:
		var key := "target%d" % i
		var target: Node3D = actors.get(key)
		if is_instance_valid(target) and i == 2 and t >= 0.75 and not combined:
			target.free()
			actors.erase(key)
			target = null
			transfer_drops += 1
		if is_instance_valid(target):
			target.position = _target_position(i, t, combined)
		var elapsed := t - LEAD - i * 0.016
		# Two discrete packets from the same real pair, each with a quiet gap.
		var p := (elapsed - 0.80 if elapsed >= 0.80 else elapsed) / 0.63
		var start := Vector3.ZERO
		var end := Vector3.ZERO
		if is_instance_valid(source) and is_instance_valid(target):
			start = source.global_position + Vector3.UP * (0.43 + i * 0.12)
			end = target.global_position + Vector3.UP * (0.28 + i * 0.10)
		else:
			p = 1.0
		var tint: Color = [ICE, WHITE, GRAPHITE][i]
		_cloud("link%d" % i, &"transfer", p, start, end, 4 if basic else 8, tint, tint.lightened(0.12), 0.088, 0.12)


func stats() -> Dictionary:
	var configured := 0
	var drawn := 0
	for field in clouds.values():
		configured += field.multimesh.instance_count
		var visible_count: int = field.multimesh.visible_instance_count
		drawn += field.multimesh.instance_count if visible_count < 0 else visible_count
	return {"active_effects": clouds.size(), "configured_particles": configured,
		"submitted_fragments": drawn, "enemy_alive": enemy_alive.duplicate(),
		"gate_unlocked": gate_unlocked, "spawn_state": spawn_state, "endpoint_drops": transfer_drops}
