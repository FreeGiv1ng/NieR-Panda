extends Node3D

const T := preload("res://scripts/combat/tuning.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
const Parts := preload("res://scripts/combat/parts.gd")
const Catalog := preload("res://scripts/enemies/enemy_catalog.gd")
const Presentation := preload("res://scripts/enemies/enemy_view.gd")

var key: String
var kind: String
var cfg: Dictionary
var born: float
var next_fire := INF
var volley := 0
var combat: Node3D
var view: Presentation
var death_at := INF
var _last_hit_pose := Transform3D.IDENTITY
var _cycle_start := 0.0


func setup(world: Node3D, stable_key: String, species: String, point: Vector3, at: float, overrides: Dictionary = {}) -> bool:
	if combat != null or stable_key.is_empty() or not point.is_finite() or not is_finite(at) or world.targets.has(stable_key):
		return false
	if world.failed or world.mission == null or world.mission.status != "active":
		return false
	cfg = Catalog.config(species, overrides)
	if cfg.is_empty():
		return false
	key = stable_key
	kind = species
	combat = world
	born = at
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(cfg.yaw_degrees)), point)
	view = Presentation.new()
	add_child(view)
	view.setup(cfg.model, key, cfg.safety_radius)
	if kind == "N04-S":
		var parts := Parts.read_parts(view.model, T.SHOT_HEIGHT)
		if parts.is_empty():
			return false
		combat.add_parts_target(key, parts, pose, cfg.hp, "white", cfg.radius, 1)
	else:
		combat.add_target(key, point, cfg.radius, cfg.hp, 1)
	if not combat.targets.has(key):
		return false
	combat.targets[key].pose = pose
	combat.targets[key].next_pose = pose
	transform = pose
	if cfg.has("first"):
		next_fire = born + cfg.first
		_cycle_start = next_fire
	return true


func live() -> bool:
	return is_instance_valid(combat) and combat.targets.has(key) and combat.targets[key].hp > 0


func plan_motion(dt: float, player_point: Vector3) -> void:
	if not live() or combat.failed or combat.mission.status != "active":
		return
	var body: Dictionary = combat.targets[key]
	var pose: Transform3D = body.pose
	body.next_pose = pose
	if kind == "N01":
		var aim := Vector3(Mission.GUARD_CENTER.x, 0, Mission.GUARD_CENTER.y) if cfg.aim == "node" else player_point
		var aim_delta := aim - pose.origin
		if Vector2(aim_delta.x, aim_delta.z).length_squared() > 1e-12:
			body.next_pose = Transform3D(Basis(Vector3.UP, atan2(-aim_delta.x, -aim_delta.z)), pose.origin)
		return
	if not cfg.has("move_speed"):
		return
	var offset := player_point - pose.origin
	offset.y = 0.0
	if offset.is_zero_approx():
		return
	var displacement := offset.limit_length(cfg.move_speed * dt)
	# RoomShell builds the barrier boxes exactly on the edges of these four clear sizes.
	# Leave the rotating model's full safety disk inside each physical wall.
	var room := combat.get_parent()
	var cap := Vector2(room.clear_columns, room.clear_rows) * 0.5 - Vector2.ONE * float(cfg.safety_radius)
	var end := pose.origin + displacement
	end.x = clampf(end.x, -cap.x, cap.x)
	end.z = clampf(end.z, -cap.y, cap.y)
	var yaw := atan2(-offset.x, -offset.z)
	if kind == "N04-S":
		yaw = rotate_toward(pose.basis.get_euler().y, yaw, deg_to_rad(cfg.turn_degrees) * dt)
	body.next_pose = Transform3D(Basis(Vector3.UP, yaw), end)


func volley_plan(at: float, player_point: Vector3) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var pose: Transform3D = combat.target_pose_at(key, at)
	var heading := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(cfg.yaw_degrees))
	if kind in ["N01", "N02"]:
		var aim := Vector3(Mission.GUARD_CENTER.x, 0, Mission.GUARD_CENTER.y) if cfg.aim == "node" else player_point
		var offset := aim - pose.origin
		offset.y = 0.0
		if not offset.is_zero_approx():
			heading = offset.normalized()
	elif kind == "N03":
		heading = heading.rotated(Vector3.UP, deg_to_rad(cfg.ring_offset_degrees) * volley)
	else:
		heading = heading.rotated(Vector3.UP, deg_to_rad(cfg.spin_degrees) * (at - born))
	for i in int(cfg.count):
		var angle := TAU * i / float(cfg.count)
		if kind == "N02":
			angle = deg_to_rad(cfg.fan_degrees) * (float(i) / maxi(1, cfg.count - 1) - 0.5) if cfg.count > 1 else 0.0
		var direction := heading.rotated(Vector3.UP, angle)
		plan.append({"kind":Catalog.bullet_kind(cfg.pattern,i,volley),"origin":pose.origin + Vector3.UP * T.SHOT_HEIGHT,
				"dir":direction,"slot":i})
	return plan


func fire(at: float, player_point: Vector3) -> void:
	if not live() or combat.failed or combat.mission.status != "active" or not is_finite(next_fire):
		return
	if absf(at - next_fire) > T.TIME_EPS:
		return
	var first := Vector3.INF
	for shot in volley_plan(at, player_point):
		var id: int = combat.spawn_shot(shot.kind, shot.origin, shot.dir, at, T.ENEMY_SPEED, 1, T.ENEMY_LIFE,
				true, cfg.get("node_damage_allowed", false), cfg.get("intended_target", "player"))
		if id > 0:
			if not first.is_finite():
				first = shot.origin
			combat.shots[id].source_key = key
			combat.shots[id].volley = volley
			combat.shots[id].slot = shot.slot
	if first.is_finite():
		combat.resolved.emit({"type":"enemy_volley", "time":at, "source":key, "position":first})
	volley += 1
	next_fire += cfg.period
	if kind == "N03-R" and next_fire >= _cycle_start + cfg.active_time - 1e-12:
		_cycle_start += cfg.active_time + cfg.rest_time
		next_fire = _cycle_start
	# At a huge absolute time even a legal interval may be below the float's ULP.
	# End this schedule when its next deadline is no longer representable.
	if next_fire <= at or not is_finite(next_fire):
		next_fire = INF


func on_combat(event: Dictionary) -> void:
	if event.get("target", "") != key:
		return
	if event.type == "target_hit":
		_last_hit_pose = event.target_pose
		var hit_point: Vector3 = event.position
		if not event.witness_xz_by_part.is_empty():
			var xz: Vector2 = event.witness_xz_by_part.values()[0]
			hit_point.x = xz.x
			hit_point.z = xz.y
		view.hit(event.time, event.amount == 0, hit_point)
	elif event.type == "target_death":
		death_at = event.time
		next_fire = INF
		transform = _last_hit_pose


func sync(at: float) -> void:
	if not is_instance_valid(combat) or not combat.targets.has(key):
		return
	var target: Dictionary = combat.targets[key]
	if target.hp > 0:
		transform = target.pose
	var source: Dictionary = combat.targets.get(target.protector, {})
	var protected_now: bool = target.hp > 0 and not source.is_empty() and int(source.hp) > 0
	view.sample(at, death_at, protected_now, source.get("point", Vector3.ZERO), born)
