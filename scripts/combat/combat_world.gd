extends Node3D

const T := preload("res://scripts/combat/tuning.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
const G := preload("res://scripts/combat/geometry.gd")
const Parts := preload("res://scripts/combat/parts.gd")
const VIEWS := {
	"player": preload("res://assets/projectiles/p2_c/player.tscn"),
	"y": preload("res://assets/projectiles/p2_c/y.tscn"),
	"n": preload("res://assets/projectiles/p2_c/n.tscn")
}

signal resolved(event: Dictionary)

var shots := {}
var targets := {}
var walls: Array = []
var _max_hp := T.BASE_HP
var max_hp: int:
	get: return _max_hp
var hp: int = T.BASE_HP:
	set(value): hp = clampi(value, 0, _max_hp)
var _reward_near_until := -INF
var failed := false
var failed_at := -1.0
var protected_until := -INF
var dash_from := -INF
var dash_until := -INF
# Bound only to this CombatWorld's generation, independently of observers.
var resources: RefCounted
var mission: Mission
var last_graze_queries := 0
var _supply_sequence := 0
var _pulse_sequence := 0
# Optional independently timed immunity. P3-C supplies this only in fixtures.
var immunity_intervals: Array[Vector2] = []
var last_checks := 0
var last_step_usec := 0
var measure_parts := false
var last_parts_queries := 0
var last_parts_usec := 0
var _next_id := 1
var _start := 0.0
var _duration := 0.0
var _queue: Array[Dictionary] = []
var enemy_clock: Node
var _player_path: Array
var _sweeping := false
var _enemy_pending := false
var group_through := -INF


func set_life(current: int, maximum: int) -> bool:
	if maximum not in [T.BASE_HP, T.EXPANDED_HP] or current <= 0 or current > maximum or failed:
		return false
	_max_hp = maximum
	hp = current
	return true


func set_room_walls(room: Node3D) -> void:
	walls = G.wall_shapes(room)


# Only safe passage or a completed encounter may change spatial frame.
# In-flight player shots and their outstanding right-edge wall contacts stay
# on their original timeline and keep their identities.
func enter_frame(next_mission: Mission, offset: Vector3) -> void:
	targets.clear()
	_reward_near_until = -INF
	mission = next_mission
	for shot: Dictionary in shots.values():
		shot.origin += offset
		shot.pos += offset
		shot.view.position = shot.pos
	for event in _queue:
		if event.has("center"):
			event.center += offset
		if event.has("polygon"):
			var polygon: PackedVector2Array = event.polygon
			event.polygon = Transform2D(0.0, Vector2(offset.x, offset.z)) * polygon


func spawn_paid_player(origin: Vector3, direction: Vector3, born: float, permit: Callable) -> int:
	if failed or not _valid_origin(origin, direction, born) or not permit.is_valid() or not permit.call():
		return 0
	return _spawn("player", origin, direction, born, T.PLAYER_SPEED, 1, T.PLAYER_LIFE)


func spawn_shot(kind: String, origin: Vector3, direction: Vector3, born: float,
		speed: float = -1.0, damage: int = 1, lifetime: float = -1.0, graze_allowed: bool = true,
		node_damage_allowed: bool = false, intended_target: String = "player") -> int:
	if (kind != "y" and kind != "n") or (mission != null and mission.status != "active"):
		return 0
	return _spawn(kind, origin, direction, born, T.ENEMY_SPEED if speed == -1.0 else speed,
			damage, T.ENEMY_LIFE if lifetime == -1.0 else lifetime, graze_allowed, node_damage_allowed, intended_target)


func _valid_origin(origin: Vector3, direction: Vector3, born: float) -> bool:
	return origin.is_finite() and direction.is_finite() and is_finite(born) and _xz(direction).length_squared() > 1e-12


func _spawn(kind: String, origin: Vector3, direction: Vector3, born: float,
		speed: float, damage: int, lifetime: float, graze_allowed: bool = true,
		node_damage_allowed: bool = false, intended_target: String = "player") -> int:
	if failed or not _valid_origin(origin, direction, born) or damage <= 0 or not is_finite(speed) or not is_finite(lifetime) or speed < 0 or lifetime <= 0:
		return 0
	var id := _next_id
	_next_id += 1
	direction.y = 0
	direction = direction.normalized()
	var view: Node3D = VIEWS[kind].instantiate()
	add_child(view)
	view.position = origin
	view.rotation.y = atan2(-direction.x, -direction.z)
	var shot := {"id":id, "kind":kind, "faction":"player" if kind == "player" else "enemy",
			"interceptable":kind == "y", "origin":origin, "born":born, "pos":origin,
			"dir":direction, "speed":speed, "damage":damage, "expires":born+lifetime, "view":view}
	shot.graze_state = "fresh" if kind != "player" and graze_allowed and resources != null else "disabled"
	shot.node_damage_allowed = node_damage_allowed
	shot.intended_target = intended_target if kind != "player" else "aim"
	shots[id] = shot
	_emit("shot", born, {"id":id,"kind":kind,"position":origin,"direction":direction,"speed":speed,
			"damage":damage,"faction":shot.faction,"interceptable":shot.interceptable,"expires":shot.expires})
	return id


func add_target(key: String, point: Vector3, radius: float, health: int, contact_damage: int = 0) -> bool:
	if key.is_empty() or targets.has(key) or (mission != null and mission.status != "active"):
		return false
	var pose := Transform3D(Basis.IDENTITY, point)
	targets[key] = {"point":point,"pose":pose,"next_pose":pose,"hp":health,"radius":radius,
			"contact_damage":contact_damage,"parts":{},"policy":"","protector":"","protection":""}
	return true


func add_parts_target(key: String, parts: Dictionary, pose: Transform3D, health: int,
		policy: String = "white", contact_radius: float = 0.0, contact_damage: int = 0) -> bool:
	if not add_target(key, pose.origin, contact_radius, health, contact_damage):
		return false
	targets[key].merge({"pose":pose,"next_pose":pose,"parts":parts,"policy":policy}, true)
	return true


func clear_combat(reason: String, time: float) -> void:
	# The owner closes this clock: no further input can arrive at its end.
	_settle()
	for id: int in shots.keys():
		_exit(id, time, reason)
	targets.clear()
	_queue.clear()
	immunity_intervals.clear()
	dash_from = -INF
	dash_until = -INF
	if mission != null:
		_set_supply(false, time)
	resources = null


# Old right-end groups still within the tie tolerance must see this instant's
# legal inputs. Older contacts, including death, commit before a new request.
func settle_before_requests(at: float) -> void:
	if not _queue.is_empty():
		_settle(at)


# Resource integration can advance only as far as the first unresolved
# absolute contact, including a potentially lethal open right-end group.
func settled_until(end_time: float) -> float:
	if failed:
		return minf(end_time,failed_at)
	if mission != null and mission.status == "failure":
		return minf(end_time, mission.terminal_at)
	var limit := end_time
	for e: Dictionary in _queue:
		limit = minf(limit,e.at)
	return limit


static func pulse_contains(center: Vector3, point: Vector3, object_radius: float = 0.0) -> bool:
	return _xz(center-point).length() <= T.PULSE_RADIUS + object_radius + G.EPS


func request_pulse(at: float, center: Vector3) -> void:
	if failed:
		return
	_pulse_sequence += 1
	_schedule("pulse",at,{"id":-_pulse_sequence,"center":center})


func _emit(kind: String, time: float, fields: Dictionary) -> void:
	fields.type = kind
	fields.time = time
	resolved.emit(fields)


static func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x,v.z)


static func _position(s: Dictionary, t: float) -> Vector3:
	return s.origin + s.dir * (s.speed * maxf(0, t - s.born))


func _exit(id: int, time: float, reason: String) -> void:
	if not shots.has(id):
		return
	var s: Dictionary = shots[id]
	time = maxf(time,s.born)
	_reject_graze(s,time,reason)
	shots.erase(id)
	s.view.free()
	_emit("exit", time, {"id":id,"kind":s.kind,"position":_position(s,time),"reason":reason})


# Every candidate is scheduled at its earliest swept contact in absolute seconds.
# Inactive interval endpoints (birth, expiry and protection end) are explicit.
func step(start: float, dt: float, player_path: Array) -> void:
	if failed or dt <= 0 or (mission != null and mission.status == "failure"):
		return
	var timer := Time.get_ticks_usec()
	_start = start
	_duration = dt
	_player_path = player_path
	_sweeping = true
	# The previous tick may have left its right-boundary contact group here.
	last_checks = 0
	last_graze_queries = 0
	last_parts_queries = 0
	last_parts_usec = 0
	if dash_from == start and dash_until > start:
		_extend_graze_coverage(start)
	if mission != null and mission.status == "active":
		_mission_candidates(start, dt, player_path)
	if mission != null and not mission.reward_id.is_empty():
		_reward_candidates(start, dt, player_path)
	_collect_shots(shots.values(), player_path)
	for key: String in targets:
		_body_contact(key, start)
	_schedule_enemy_action()
	_settle(start + dt)
	for s: Dictionary in shots.values():
		s.pos = _position(s,start+dt)
		s.view.position = s.pos
	for a: Dictionary in targets.values():
		if a.has("death_pose"):
			a.next_pose = a.death_pose
		elif failed:
			a.next_pose = _pose_at(a, failed_at)
		elif enemy_clock != null and mission.status != "active":
			a.next_pose = _pose_at(a, mission.terminal_at)
		a.pose = a.next_pose
		a.point = a.pose.origin
	_sweeping = false
	last_step_usec = Time.get_ticks_usec() - timer


func _collect_shots(batch: Array, player_path: Array, new_volley := false) -> void:
	var allies: Array[Dictionary] = []
	var interceptable: Array[Dictionary] = []
	for s: Dictionary in batch:
		var begin := maxf(_start, s.born)
		var end := minf(_start + _duration, s.expires)
		if end < begin:
			continue
		var p := _xz(_position(s,begin))
		var d := _xz(_position(s,end)) - p
		var facing := _xz(s.dir)
		for wall: Dictionary in walls:
			if wall.has("bounds") and not _near_bounds(p,d,wall.bounds,0.45):
				continue
			last_checks += 1
			var hit := G.wall_entry(p,d,facing,wall,s.kind)
			if hit >= 0:
				_schedule("wall",lerpf(begin,end,hit),{"id":s.id,"target":wall.id,"polygon":wall.polygon,
						"initial_overlap_or_touch":hit==0})
		if s.kind == "player":
			allies.append(s)
			_target_contacts(s, begin, end)
		else:
			if mission != null and mission.room == "B" and enemy_clock != null and enemy_clock.boss != null:
				var boss = enemy_clock.boss
				if boss.block_foreign_shots and s.get("source_key","") != boss.key:
					var blocked := G.circle_entry(p - _xz(boss.CENTER),d,boss.BODY_RADIUS + T.ENEMY_RADIUS)
					if blocked >= 0:
						_schedule("core_block",lerpf(begin,end,blocked),{"id":s.id,"target":boss.key})
			if mission != null and mission.guard_running() and s.node_damage_allowed:
				var entry := G.circle_entry(p - Mission.GUARD_CENTER, d, Mission.GUARD_RADIUS + T.ENEMY_RADIUS)
				if entry >= 0.0:
					_schedule("node_hit", lerpf(begin, end, entry), {"id":s.id})
			if s.interceptable:
				interceptable.append(s)
			_path_danger(s.id, "", s.damage, s.origin, s.dir*s.speed, s.born,
					T.ENEMY_RADIUS, begin, end, player_path)
		if s.expires <= _start + _duration:
			_schedule("expiry",s.expires,{"id":s.id})
	if new_volley and not interceptable.is_empty():
		# Dispatch can only add hostile shots. Intersect the new volley with
		# surviving player shots, including births at this same boundary.
		for s: Dictionary in shots.values():
			if s.kind == "player":
				allies.append(s)
	for ally: Dictionary in allies:
		for enemy: Dictionary in interceptable:
			_intercept(ally,enemy)


func _body_contact(key: String, begin: float) -> void:
	var target: Dictionary = targets[key]
	var duration := _motion_duration(target)
	if duration > 0 and target.hp > 0 and target.contact_damage > 0 and (mission == null or mission.status == "active"):
		_path_danger(0,key,target.contact_damage,target.point,
				(target.next_pose.origin-target.point)/duration,begin,target.radius,begin,_start+_duration,_player_path)


func _motion_duration(a: Dictionary) -> float:
	var born: float = a.get("active_from", -INF)
	return _duration if born <= _start else maxf(0, _start + _duration - born)


func _pose_at(a: Dictionary, at: float) -> Transform3D:
	var duration := _motion_duration(a)
	if duration <= 0:
		return a.pose
	var begin := maxf(_start, a.get("active_from", -INF))
	return a.pose.interpolate_with(a.next_pose, clampf((at-begin)/duration,0,1))


func target_pose_at(key: String, at: float) -> Transform3D:
	var a: Dictionary = targets[key]
	return _pose_at(a, at) if _sweeping else a.pose


func _schedule_enemy_action() -> void:
	if enemy_clock == null or _enemy_pending or not _sweeping:
		return
	var due: float = enemy_clock.next_enemy_action()
	if due <= _start + _duration:
		_schedule("enemy_due", due, {"id":0})
		_enemy_pending = true


func _player_at(at: float) -> Vector3:
	var point: Vector3 = _player_path.back().to
	var fraction := clampf((at - _start) / _duration, 0, 1)
	for seg: Dictionary in _player_path:
		if seg.t1 >= fraction and seg.t1 > seg.t0:
			point = seg.from.lerp(seg.to, clampf((fraction-seg.t0)/(seg.t1-seg.t0),0,1))
			break
	return point


func _collect_volley(first_id: int) -> void:
	var batch := []
	for id in range(first_id, _next_id):
		if shots.has(id):
			batch.append(shots[id])
	if not batch.is_empty():
		_collect_shots(batch, _player_path, true)


# Pulse and spread have already changed the grid. Read the outcome of the
# currently present contacts without paying damage or consuming projectiles.
# New Y identities follow all existing opponents in each white shot's contest.
func _collect_surviving_emitters(group: Array[Dictionary], at: float, group_end: float,
		pulses: Array[Dictionary], deferred: Dictionary) -> void:
	if enemy_clock == null or failed or mission.status != "active":
		return
	var hp_after := {}
	var spent := _project_hits(group, hp_after)
	var node_shots := {}
	for e: Dictionary in group:
		if e.kind == "node_hit" and shots.has(e.id) and not spent.has(e.id):
			node_shots[e.id] = true
	var conditional_bodies := {}
	for e: Dictionary in group:
		if e.kind != "danger" or spent.has(e.id) or not _danger_present(e):
			continue
		if mission.node_first and node_shots.has(e.id):
			continue
		var vulnerable := _group_vulnerable_at(e.at, group_end)
		if vulnerable > e.at and vulnerable > minf(e.end, group_end):
			continue
		if e.id == 0 and not e.has("cell") and hp_after.get(e.target, targets[e.target].hp) == 0:
			if e.amount >= hp:
				conditional_bodies[e.target] = true
			continue
		if e.amount >= hp:
			return
		node_shots.erase(e.id)
	if mission.room == "R5":
		if node_shots.size() >= mission.integrity or mission.deadline <= group_end:
			return
	if mission.goals_completed(targets, hp_after):
		return
	var emitters: Array = enemy_clock.surviving_emitters(at, hp_after)
	var point := _player_at(at)
	if not conditional_bodies.is_empty() and not emitters.is_empty():
		# Replan before committing: withholding a volley may change who can
		# fire in each round, and hence the relative order of real shot IDs.
		while _defer_terminal_cycles(group, at, point, group_end, pulses, hp_after, conditional_bodies, deferred):
			pass
	for actor in emitters:
		if not deferred.has(actor.key):
			actor.fire(at, point)


func _project_hits(group: Array[Dictionary], hp_after: Dictionary, proposed_y: Dictionary = {}) -> Dictionary:
	var spent := {}
	_cancel_pairs(group, spent, proposed_y)
	for e in group:
		if e.kind in ["wall","core_block"]:
			spent[e.id] = true
	_target_hits(group, spent, hp_after)
	return spent


# DEC-119. Follow the same survival rounds and relative volley slots as real
# dispatch. Only an interception by a Y can change a white shot's recipient.
# This projection never advances an actor's clock or allocates a real shot.
func _defer_terminal_cycles(group: Array[Dictionary], at: float, point: Vector3, group_end: float,
		pulses: Array[Dictionary], base_hp: Dictionary, bodies: Dictionary, deferred: Dictionary) -> bool:
	var contacts := group.duplicate()
	var hp_after := base_hp
	var proposed_y := {}
	var visited := deferred.duplicate()
	var rounds: Array[Dictionary] = []
	var graph := {}
	var next_id := _next_id
	while true:
		var round_slots := {}
		for actor in enemy_clock.surviving_emitters(at, hp_after):
			if visited.has(actor.key):
				continue
			visited[actor.key] = true
			for shot: Dictionary in actor.volley_plan(at, point):
				var id := next_id
				next_id += 1
				if shot.kind != "y":
					continue
				var orb := {"id":id,"origin":shot.origin,"born":at,"dir":Vector3(shot.dir).normalized(),
							"speed":shot.get("speed",T.ENEMY_SPEED),"expires":at+T.ENEMY_LIFE}
				if pulses.any(func(p): return _pulse_hits(p,orb)):
					continue
				for white: Dictionary in shots.values():
					if white.kind != "player":
						continue
					var contact := _intercept_contact(white, orb)
					if contact.is_empty() or contact.at > group_end:
						continue
					contacts.append(contact)
					proposed_y[id] = true
					round_slots.get_or_add(actor.key, {})[id] = true
					_connect_projection(graph, actor.key, white.id)
		if round_slots.is_empty():
			return false
		rounds.append(round_slots)
		contacts.sort_custom(_identity_order)
		hp_after = {}
		_project_hits(contacts, hp_after, proposed_y)
		var rescued := bodies.keys().filter(func(key): return hp_after.get(key, targets[key].hp) > 0)
		if rescued.is_empty():
			continue
		var prior_count := deferred.size()
		# Geometry bounds the search. A candidate link alone never blocks fire.
		for e in group:
			if e.kind == "target" and base_hp.get(e.target, -1) == 0:
				_connect_projection(graph, e.target, e.id)
				var body: Dictionary = targets[e.target]
				if body.protection == "ordinary":
					_connect_projection(graph, e.target, body.protector)
		for key: String in rescued:
			_mark_cycle_sources(key, graph, rounds, contacts, base_hp, deferred)
		return deferred.size() > prior_count
	return false


func _connect_projection(graph: Dictionary, a: Variant, b: Variant) -> void:
	graph.get_or_add(a, {})[b] = true
	graph.get_or_add(b, {})[a] = true


# Trace each actual causal alternative, including joint rescues and a second
# Y that could replace the first winner. Never choose one sufficient subset
# by actor order. Each unexplored alternative omits a member of this witness.
func _mark_cycle_sources(body: String, graph: Dictionary, rounds: Array[Dictionary],
		contacts: Array[Dictionary], base_hp: Dictionary, deferred: Dictionary) -> void:
	var connected := {body:true}
	var frontier := [body]
	while not frontier.is_empty():
		for other in graph.get(frontier.pop_back(), {}):
			if not connected.has(other):
				connected[other] = true
				frontier.append(other)
	var sources := []
	for slots in rounds:
		for key: String in slots:
			if connected.has(key):
				sources.append(key)
	var pending := [sources]
	var seen := {}
	var cache := {}
	while not pending.is_empty():
		var pool: Array = pending.pop_back()
		if seen.has(pool) or pool.all(func(key): return deferred.has(key)):
			continue
		seen[pool] = true
		if not _rescues_body(body, pool, rounds, contacts, base_hp, cache):
			continue
		var witness := pool.duplicate()
		for key: String in pool:
			var without := witness.duplicate()
			without.erase(key)
			if _rescues_body(body, without, rounds, contacts, base_hp, cache):
				witness = without
		for key: String in witness:
			deferred[key] = true
			var alternative := pool.duplicate()
			alternative.erase(key)
			pending.append(alternative)


# Within this recorded order, adding Y slots can only remove white hits or
# preserve an ordinary protector. A later-round shooter must still survive
# its own incoming hits using the selected earlier rounds.
func _rescues_body(body: String, sources: Array, rounds: Array[Dictionary],
		contacts: Array[Dictionary], base_hp: Dictionary, cache: Dictionary) -> bool:
	if cache.has(sources):
		return cache[sources]
	var allowed_y := {}
	var hp_after := base_hp
	for slots in rounds:
		var before := allowed_y.size()
		for key: String in sources:
			if slots.has(key) and hp_after.get(key, targets[key].hp) > 0:
				allowed_y.merge(slots[key])
		if allowed_y.size() == before:
			break
		hp_after = {}
		_project_hits(contacts, hp_after, allowed_y)
		if hp_after.get(body, targets[body].hp) > 0:
			cache[sources] = true
			return true
	cache[sources] = false
	return false


func _expand_due_group(group: Array[Dictionary], at: float, group_end: float, pulses: Array[Dictionary]) -> void:
	# Each pass advances real shooters' individual clocks. A newly resolved
	# interception may allow a second shooter to survive an independent hit.
	var deferred := {}
	while true:
		var first_id := _next_id
		_collect_surviving_emitters(group, at, group_end, pulses, deferred)
		if first_id == _next_id:
			return
		_collect_volley(first_id)
		_queue.sort_custom(func(a,b): return a.at < b.at)
		var additions: Array[Dictionary] = []
		while not _queue.is_empty() and _queue.front().at <= group_end:
			additions.append(_queue.pop_front())
		for e in _unique_contacts(additions):
			if e.kind == "graze_enter" and shots.has(e.id):
				_enter_graze(shots[e.id],e.at,group_end)
			group.append(e)
		for pulse in pulses:
			pulse.cleared.append_array(_clear_pulse_shots(pulse, first_id))
		group.sort_custom(_identity_order)


func _dispatch_enemy(at: float) -> void:
	_enemy_pending = false
	if enemy_clock == null or failed or mission.status != "active":
		return
	var first_id := _next_id
	var previous := targets.size()
	enemy_clock.dispatch_enemy_action(at, _player_at(at), _start + _duration)
	_collect_volley(first_id)
	var added := targets.keys().slice(previous)
	for key: String in added:
		_body_contact(key, maxf(at, _start))
	for s: Dictionary in shots.values():
		if s.kind == "player" and not added.is_empty():
			var begin := maxf(_start, maxf(at,s.born))
			var end := minf(_start + _duration,s.expires)
			if end >= begin:
				_target_contacts(s, begin, end, added)
	_schedule_enemy_action()
	_queue.sort_custom(func(a,b): return a.at < b.at)


static func _near_bounds(p: Vector2, d: Vector2, bounds: Rect2, margin: float) -> bool:
	return bounds.grow(margin).intersects(Rect2(p,Vector2.ZERO).expand(p+d),true)


func _schedule(kind: String, at: float, data: Dictionary) -> void:
	data.kind = kind
	data.at = at
	_queue.append(data)


func _target_contacts(s: Dictionary, begin: float, end: float, keys: Array = []) -> void:
	var p := _xz(_position(s,begin))
	var d := _xz(_position(s,end))-p
	for key: String in (targets.keys() if keys.is_empty() else keys):
		var a: Dictionary = targets[key]
		if a.hp <= 0 or (mission != null and mission.status != "active"):
			continue
		var first := _pose_at(a,begin)
		var last := _pose_at(a,end)
		var contact_time := INF
		var parts: Array = []
		var witnesses := {}
		var born_inside := false
		last_checks += 1
		if a.parts.is_empty():
			var entry := G.box_circle_entry(p,d,_xz(s.dir),_xz(first.origin),_xz(last.origin-first.origin),a.radius)
			if entry >= 0:
				contact_time = lerpf(begin,end,entry)
				parts = ["black"]
		else:
			var start_usec := Time.get_ticks_usec() if measure_parts else 0
			var hits := Parts.contacts(a.parts,first,last,p,d,_xz(s.dir),s.origin.y)
			if measure_parts:
				last_parts_queries += 1
				last_parts_usec += Time.get_ticks_usec() - start_usec
			for hit: Dictionary in hits:
				contact_time = minf(contact_time,lerpf(begin,end,hit.t))
			for hit: Dictionary in hits:
				if lerpf(begin,end,hit.t) <= contact_time + T.TIME_EPS:
					parts.append(hit.part)
					witnesses[hit.part] = hit.witness
					if begin == s.born and hit.initial and hit.center_inside:
						born_inside = true
			if begin == s.born and parts.size() == 2 and hits.all(func(h): return h.initial and h.center_on_edge):
				born_inside = true
		if not parts.is_empty():
			_schedule("target",contact_time,{"id":s.id,"target":key,"parts":parts,
					"witnesses":witnesses,"born_inside":born_inside,"initial_overlap_or_touch":contact_time==begin,
					"pose":_pose_at(a,contact_time),
					"linear_velocity":(a.next_pose.origin-a.pose.origin)/maxf(_motion_duration(a),1e-15),
					"angular_velocity":Vector3.UP*a.pose.basis.z.signed_angle_to(a.next_pose.basis.z,Vector3.UP)/maxf(_motion_duration(a),1e-15)})


func _intercept(a: Dictionary, b: Dictionary) -> void:
	var contact := _intercept_contact(a, b)
	if not contact.is_empty():
		_queue.append(contact)


func _intercept_contact(a: Dictionary, b: Dictionary) -> Dictionary:
	var begin := maxf(_start,maxf(a.born,b.born))
	var end := minf(_start+_duration,minf(a.expires,b.expires))
	if begin > end:
		return {}
	var p := _xz(_position(a,begin))
	var q := _xz(_position(b,begin))
	var ad: Vector2 = _xz(a.dir)*a.speed*(end-begin)
	var bd: Vector2 = _xz(b.dir)*b.speed*(end-begin)
	if not _near_bounds(p-q,ad-bd,Rect2(Vector2.ZERO,Vector2.ZERO),0.74):
		return {}
	last_checks += 1
	var f := G.box_circle_entry(p,ad,_xz(a.dir),q,bd,T.ENEMY_RADIUS)
	if f >= 0:
		return {"kind":"cancel","at":lerpf(begin,end,f),"id":a.id,"other":b.id,"initial_overlap_or_touch":f==0}
	return {}


# Obtain both entry and exit of each convex overlap. A transition out of immunity
# can make a contact effective inside that interval, without another crossing.
func _path_danger(id: int, target: String, amount: int, origin: Vector3, velocity: Vector3,
		born: float, radius: float, begin: float, end: float, path: Array) -> void:
	for seg: Dictionary in path:
		var lo := maxf(begin,_start+seg.t0*_duration)
		var hi := minf(end,_start+seg.t1*_duration)
		if hi < lo or seg.t1 <= seg.t0:
			continue
		var pv: Vector3 = (seg.to-seg.from)/((seg.t1-seg.t0)*_duration)
		var player: Vector3 = seg.from+pv*(lo-(_start+seg.t0*_duration))
		var p := _xz(origin+velocity*(lo-born)-player)
		var v := velocity-pv
		var d := _xz(v)*(hi-lo)
		if id != 0 and resources != null and shots[id].graze_state in ["fresh","inside"]:
			_path_graze(shots[id],p,d,lo,hi)
		var r := radius+T.HURT_RADIUS
		if not _near_bounds(p,d,Rect2(Vector2.ZERO,Vector2.ZERO),r+0.00001):
			continue
		last_checks += 1
		var entry := G.circle_entry(p,d,r)
		if entry < 0:
			continue
		var leave := G.circle_entry(p+d,-d,r)
		var t := lerpf(lo,hi,entry)
		_schedule("danger",t,{"id":id,"target":target,"amount":amount,"end":lerpf(hi,lo,maxf(0,leave)),
				"relative_velocity":v,"player_position":player+pv*(t-lo),"player_velocity":pv,
				"source_center":origin+velocity*(t-born),"source_velocity":velocity,"initial_overlap_or_touch":entry==0})


func _path_graze(s: Dictionary, p: Vector2, d: Vector2, lo: float, hi: float) -> void:
	var r := T.GRAZE_RADIUS + T.ENEMY_RADIUS
	if not _near_bounds(p,d,Rect2(Vector2.ZERO,Vector2.ZERO),r+G.EPS):
		return
	last_graze_queries += 1
	var entry := G.circle_entry(p,d,r)
	if entry < 0:
		return
	if s.graze_state == "fresh":
		_schedule("graze_enter",lerpf(lo,hi,entry),{"id":s.id})
	# A segment ending exactly on the boundary can turn back inside next.
	# A positive exterior continuation proves departure, including tangency.
	if (p+d).length() > r+G.EPS:
		var reverse_entry := G.circle_entry(p+d,-d,r)
		if reverse_entry >= 0:
			_schedule("graze_leave",lerpf(hi,lo,reverse_entry),{"id":s.id})


func _enter_graze(s: Dictionary, at: float, group_end: float) -> void:
	if s.graze_state != "fresh":
		return
	s.graze_state = "inside"
	s.graze_entered = at
	s.graze_immune_through = _group_vulnerable_at(at,group_end)
	s.graze_started_immune = s.graze_immune_through > at
	_emit("graze_enter",at,{"id":s.id,"kind":s.kind,"position":_position(s,at)})


# If an overlapping protection extends coverage, only a passage that has
# stayed protected since entry can still be an entirely invulnerable pass.
func _extend_graze_coverage(at: float) -> void:
	if resources == null:
		return
	for s: Dictionary in shots.values():
		if s.graze_state == "inside" and s.graze_immune_through >= at:
			s.graze_immune_through = _next_vulnerable(at)
			s.graze_started_immune = s.graze_immune_through > s.graze_entered


func _reject_graze(s: Dictionary, at: float, reason: String) -> void:
	if s.graze_state != "inside":
		return
	s.graze_state = "rejected"
	_emit("graze_rejected",at,{"id":s.id,"kind":s.kind,"entered":s.graze_entered,"reason":reason})


func _complete_graze(s: Dictionary, at: float) -> void:
	if s.graze_state != "inside":
		return
	if s.graze_started_immune and at <= s.graze_immune_through:
		_reject_graze(s,at,"fully_immune_pass")
		return
	s.graze_state = "rewarded"
	resources.credit_graze(at,s.id)
	_emit("graze_reward",at,{"id":s.id,"kind":s.kind,"entered":s.graze_entered,
			"reward":T.GRAZE_REWARD,"position":_position(s,at)})


func _pulse_hits(pulse: Dictionary, shot: Dictionary) -> bool:
	return shot.born <= pulse.at and shot.expires + T.TIME_EPS >= pulse.at and pulse_contains(
			pulse.center, _position(shot, pulse.at), T.ENEMY_RADIUS)


func _clear_pulse_shots(e: Dictionary, first_id := 0) -> Array[int]:
	var cleared: Array[int] = []
	for s: Dictionary in shots.values():
		if s.id >= first_id and s.kind == "y" and s.interceptable and _pulse_hits(e,s):
			cleared.append(s.id)
	cleared.sort()
	for id in cleared:
		_exit(id,e.at,"pulse")
	return cleared


func _resolve_pulse(e: Dictionary, defer_result: bool) -> void:
	var cleared := _clear_pulse_shots(e)
	if mission != null:
		var change: Dictionary = mission.grid.pulse(mission.room, e.center, T.PULSE_RADIUS)
		_emit("infection_pulse", e.at, {"change":change, "id":e.id})
	if defer_result:
		e.cleared = cleared
	else:
		_emit("pulse",e.at,{"center":e.center,"radius":T.PULSE_RADIUS,"cleared_ids":cleared})


static func _box_witness(s: Dictionary, point: Vector3, time: float) -> Vector2:
	var center := _xz(_position(s,time))
	var forward := _xz(s.dir)
	var side := forward.orthogonal()
	var offset := _xz(point)-center
	return center + forward*clampf(offset.dot(forward),-G.HALF_LENGTH,G.HALF_LENGTH) + side*clampf(offset.dot(side),-G.HALF_WIDTH,G.HALF_WIDTH)


static func _orb_wall_witness(center: Vector2, poly: PackedVector2Array) -> Vector2:
	if Geometry2D.is_point_in_polygon(center,poly):
		return center
	var best := poly[0]
	for i in poly.size():
		var near := Geometry2D.get_closest_point_to_segment(center,poly[i],poly[(i+1)%poly.size()])
		if near.distance_squared_to(center) < best.distance_squared_to(center):
			best = near
	return best


func _settle(open_end: float = INF) -> void:
	_queue.sort_custom(func(a,b): return a.at < b.at)
	var deferred_pulses: Array[Dictionary] = []
	while not _queue.is_empty() and not failed and (mission == null or mission.status != "failure"):
		var time: float = _queue.front().at
		# Only the next tick can supply all births at this very instant. Anchor
		# each group at its earliest TOI: close neighbours cannot chain a
		# future contact into an earlier group. Keep unsnapped absolute times.
		if time + T.TIME_EPS >= open_end:
			break
		var group: Array[Dictionary] = []
		group_through = time + T.TIME_EPS
		while not _queue.is_empty() and _queue.front().at <= time + T.TIME_EPS:
			group.append(_queue.pop_front())
		group = _unique_contacts(group)
		# Stable identity breaks geometrically equivalent contests, never node order.
		group.sort_custom(_identity_order)
		for e: Dictionary in group:
			if e.kind == "graze_enter" and shots.has(e.id):
				_enter_graze(shots[e.id],e.at,time+T.TIME_EPS)
		if mission != null and mission.d04 == "A":
			_settle_spread(group)
		var has_dispatch := _enemy_pending and group.any(func(row): return row.kind == "enemy_due")
		for e: Dictionary in group:
			if e.kind == "pulse":
				_resolve_pulse(e, has_dispatch)
				if has_dispatch:
					deferred_pulses.append(e)
		if mission != null and mission.d04 == "B":
			_settle_spread(group)
		if has_dispatch:
			var due: Dictionary = group.filter(func(e): return e.kind == "enemy_due").front()
			_expand_due_group(group, due.at, time + T.TIME_EPS, deferred_pulses)
		for e: Dictionary in _cancel_pairs(group, {}):
			var a: Dictionary = shots[e.id]
			var b: Dictionary = shots[e.other]
			var at: float = e.at
			_emit("cancel",at,{"id":a.id,"other":b.id,"position":_position(a,at),
					"other_position":_position(b,at),"relative_velocity":a.dir*a.speed-b.dir*b.speed,
					"initial_overlap_or_touch":e.initial_overlap_or_touch,"witness_xz":_box_witness(a,_position(b,at),at)})
			_exit(a.id,at,"cancel")
			_exit(b.id,at,"cancel")
		for e: Dictionary in group:
			if e.kind == "core_block" and shots.has(e.id):
				_emit("core_block",e.at,{"id":e.id,"target":e.target,"position":_position(shots[e.id],e.at)})
				_exit(e.id,e.at,"core_block")
			if e.kind == "wall" and shots.has(e.id):
				var s: Dictionary = shots[e.id]
				var at: float = e.at
				var point := _xz(_position(s,at))
				var witness := G.witness(G.shot_polygon(point,_xz(s.dir)),e.polygon) if s.kind=="player" else _orb_wall_witness(point,e.polygon)
				_emit("contact",at,{"id":s.id,"target":e.target,"position":_position(s,at),
						"part":"barrier","relative_velocity":s.dir*s.speed,"witness_xz":witness,
						"initial_overlap_or_touch":e.initial_overlap_or_touch})
				_exit(e.id,at,"wall")
		_settle_targets(group)
		if mission != null and mission.node_first:
			_settle_node(group)
		_settle_danger(group,time+T.TIME_EPS)
		if mission != null:
			if not mission.reward_id.is_empty():
				_settle_reward(group, time)
			if not mission.node_first:
				_settle_node(group)
			_settle_mission(group, time)
		for e: Dictionary in group:
			if e.kind == "expiry":
				_exit(e.id,e.at,"lifetime")
		for e: Dictionary in group:
			if e.kind == "graze_leave" and shots.has(e.id):
				_complete_graze(shots[e.id],e.at)
		if has_dispatch:
			var first_birth := _next_id
			for e: Dictionary in group:
				if e.kind == "enemy_due":
					_dispatch_enemy(e.at)
			# A volley is born only after survival is known. The paid pulse
			# still covers eligible shots born at its absolute instant.
			for e: Dictionary in deferred_pulses:
				e.cleared.append_array(_clear_pulse_shots(e, first_birth))
		if not deferred_pulses.is_empty() and (_queue.is_empty() or _queue.front().at > time + T.TIME_EPS):
			_finish_pulses(deferred_pulses)
	_finish_pulses(deferred_pulses)
	if failed or (mission != null and mission.status == "failure"):
		_queue.clear()


func _finish_pulses(pulses: Array[Dictionary]) -> void:
	for e: Dictionary in pulses:
		_emit("pulse",e.at,{"center":e.center,"radius":T.PULSE_RADIUS,"cleared_ids":e.cleared})
	pulses.clear()


# Adjacent sweeps can both report the same boundary. Prefer the older entry
# record, merge simultaneous target parts, and retain a danger interval's
# longest continuation so protection expiry can be tested after the seam.
static func _unique_contacts(group: Array[Dictionary]) -> Array[Dictionary]:
	var by_identity := {}
	var result: Array[Dictionary] = []
	for e in group:
		var key := [e.kind,e.id,e.get("target",""),e.get("other",0)]
		if not by_identity.has(key):
			by_identity[key] = result.size()
			result.append(e)
			continue
		var i: int = by_identity[key]
		var old := result[i]
		if e.kind == "danger" and e.end > old.end:
			old.end = e.end
			old.continuation = e
		elif e.kind == "reward_near":
			old.until = maxf(old.until, e.until)
		elif e.kind == "target":
			for part in e.parts:
				if not old.parts.has(part):
					old.parts.append(part)
					old.witnesses[part] = e.witnesses[part]
			old.born_inside = old.born_inside or e.born_inside
	return result


static func _identity_order(a: Dictionary,b: Dictionary) -> bool:
	if a.id != b.id:
		return a.id < b.id
	if a.get("other",0) != b.get("other",0):
		return a.get("other",0) < b.get("other",0)
	return a.get("target","") < b.get("target","")


func _cancel_pairs(group: Array[Dictionary], spent: Dictionary, proposed_y: Dictionary = {}) -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	for e in group:
		if e.kind == "cancel" and shots.has(e.id) and (shots.has(e.other) or proposed_y.has(e.other)) and not spent.has(e.id) and not spent.has(e.other):
			spent[e.id] = true
			spent[e.other] = true
			pairs.append(e)
	return pairs


func _target_hits(group: Array[Dictionary], spent: Dictionary, hp_after: Dictionary) -> Array[Dictionary]:
	# Snapshot living recipients so two simultaneous hits both meet a body even
	# when one is lethal. DEC-055 breaks ordinary protection at this instant;
	# DEC-064 consults the protection source's state at the start of the instant.
	var hits: Array[Dictionary] = []
	for protected_recipient: bool in [false,true]:
		for e: Dictionary in group:
			if e.kind != "target" or spent.has(e.id) or not shots.has(e.id) or not targets.has(e.target):
				continue
			var a: Dictionary = targets[e.target]
			if a.hp <= 0 or (a.protector != "") != protected_recipient:
				continue
			var part := ""
			if e.born_inside and a.policy == "reject_birth":
				part = "birth_rejected"
			elif not (e.born_inside and a.policy == ""):
				if e.parts.size() == 1:
					part = e.parts[0]
				elif a.policy in ["white","black"]:
					part = a.policy
			var blocked := false
			if protected_recipient and targets.has(a.protector):
				var core_hp: int = targets[a.protector].hp
				blocked = (core_hp if a.protection == "boss" else hp_after.get(a.protector, core_hp)) > 0
			if a.has("hp_floor"):
				blocked = blocked or a.get("waiting_source",false) or e.at <= float(a.get("shield_through",-INF)) or e.at <= float(a.get("phase_through",-INF))
			var amount: int = shots[e.id].damage if part == "black" and not blocked else 0
			var before: int = hp_after.get(e.target, a.hp)
			if a.has("hp_floor"):
				amount = mini(amount,before-int(a.hp_floor))
			hp_after[e.target] = maxi(0, before - amount)
			spent[e.id] = true
			hits.append({"contact":e,"part":part,"amount":amount,"blocked":blocked,"hp":hp_after[e.target]})
	return hits


func _settle_targets(group: Array[Dictionary]) -> void:
	for hit: Dictionary in _target_hits(group, {}, {}):
		var e: Dictionary = hit.contact
		var a: Dictionary = targets[e.target]
		var s: Dictionary = shots[e.id]
		var alive: bool = a.hp > 0
		var part: String = hit.part
		var time: float = e.at
		var pose: Transform3D = e.pose
		a.hp = hit.hp
		var witnesses := {}
		var relative_by_part := {}
		var root_relative: Vector3 = s.dir*s.speed-e.linear_velocity
		for hit_part: String in e.parts:
			witnesses[hit_part] = _box_witness(s,pose.origin,time) if a.parts.is_empty() else _xz(e.witnesses[hit_part])
			var w: Vector2 = witnesses[hit_part]
			var arm := Vector3(w.x-pose.origin.x,0,w.y-pose.origin.z)
			relative_by_part[hit_part] = root_relative-e.angular_velocity.cross(arm)
		var fields := {"id":s.id,"target":e.target,"parts":e.parts,"part":part,"hp":a.hp,
				"amount":hit.amount,"position":_position(s,time),"protected":hit.blocked,
				"root_relative_velocity":root_relative,"target_angular_velocity":e.angular_velocity,
				"relative_velocity_by_part":relative_by_part,
				"target_pose":pose,"witness_xz_by_part":witnesses,"born_inside":e.born_inside,
				"initial_overlap_or_touch":e.initial_overlap_or_touch}
		if not e.witnesses.is_empty():
			fields.witness_xyz_by_part = e.witnesses
		_emit("part_pending" if part.is_empty() else "target_hit",time,fields)
		_exit(s.id,time,"part_pending" if part.is_empty() else ("protected" if hit.blocked else part))
		if alive and a.hp == 0:
			if enemy_clock != null:
				a.death_pose = pose
			_emit("target_death",time,{"target":e.target})


func _next_vulnerable(time: float) -> float:
	var next := maxf(time,protected_until)
	# Traverse even unsorted overlapping or adjacent independent intervals.
	while true:
		var before := next
		if next >= dash_from and next < dash_until:
			next = dash_until
		for w: Vector2 in immunity_intervals:
			if next >= w.x and next < w.y:
				next = w.y
		if before == next:
			return next
	return next


# A new dash is one of this anchored instant's actions. A retained contact
# a few nanoseconds before the input boundary can belong to that very group.
# Only start eligibility is shared: resume at the exact half-open end.
func _group_vulnerable_at(at: float, group_end: float) -> float:
	if at < dash_from and dash_from <= group_end:
		return _next_vulnerable(dash_from)
	return _next_vulnerable(at)


func _danger_present(e: Dictionary, hp_after: Dictionary = {}) -> bool:
	if mission != null and mission.status != "active":
		return false
	if e.id != 0:
		return shots.has(e.id)
	if e.has("cell"):
		return mission.grid.remaining(e.cell.id).has(e.cell.offset)
	return targets.has(e.target) and hp_after.get(e.target, targets[e.target].hp) > 0


func _settle_danger(group: Array[Dictionary], group_end: float) -> void:
	var candidates: Array[Dictionary] = []
	var pending := group.duplicate()
	while not pending.is_empty():
		var e: Dictionary = pending.pop_front()
		if e.kind != "danger" or not _danger_present(e):
			continue
		var at: float = e.at
		var next := _group_vulnerable_at(at,group_end)
		var center := _xz(e.player_position)
		var offset := _xz(e.source_center)-center
		var fields := {"id":e.id,"target":e.target,"amount":e.amount,"position":e.player_position,
				"relative_velocity":e.relative_velocity,"part":"player_hurt","source_center":e.source_center,
				"witness_xz":center+offset.limit_length(T.HURT_RADIUS),"initial_overlap_or_touch":e.initial_overlap_or_touch}
		if e.id != 0:
			fields.shot_position = _position(shots[e.id],at)
		_emit("contact",at,fields.duplicate())
		if next > at:
			if e.id != 0:
				_reject_graze(shots[e.id],at,"immune_contact")
			_emit("immune",at,fields)
			var follow := _resume_contact(e,next)
			if not follow.is_empty():
				if next <= group_end:
					pending.append(follow)
				else:
					_insert_contact(follow)
		else:
			candidates.append(e)
	if candidates.is_empty():
		return
	var amount := 0
	var time := -INF
	var sources := []
	for e: Dictionary in candidates:
		amount = maxi(amount,e.amount)
		time = maxf(time,e.at)
		sources.append({"shot":e.id,"target":e.target,"damage":e.amount})
	hp = maxi(hp-amount,0)
	if hp == 0:
		failed = true
		failed_at = time
	else:
		protected_until = time+T.HURT_PROTECTION
		_extend_graze_coverage(time)
	_emit("damage",time,{"hp":hp,"amount":amount,"sources":sources})
	for e: Dictionary in candidates:
		if e.id != 0:
			_exit(e.id,time,"player_hit")
		elif hp > 0:
			var follow := _resume_contact(e,time+T.HURT_PROTECTION)
			if not follow.is_empty():
				_insert_contact(follow)
	if hp == 0:
		dash_from = -INF
		dash_until = -INF
		_emit("death",time,{"hp":0})
		if mission == null:
			for id: int in shots.keys():
				_exit(id,time,"failure")


func _resume_contact(e: Dictionary, at: float) -> Dictionary:
	if at > e.end or at <= e.at:
		return {}
	if e.has("continuation") and at >= e.continuation.at:
		e = e.continuation
	var follow := e.duplicate()
	follow.player_position += e.player_velocity*(at-e.at)
	follow.source_center += e.source_velocity*(at-e.at)
	follow.at = at
	return follow


func _insert_contact(follow: Dictionary) -> void:
	_queue.insert(_queue.bsearch_custom(follow,func(a,b): return a.at < b.at),follow)


func _reward_candidates(start: float, dt: float, path: Array) -> void:
	if mission.grid.function_state(mission.reward_id) == "spent":
		return
	for seg: Dictionary in path:
		var a := _xz(seg.from) - mission.reward_center
		var b := _xz(seg.to) - mission.reward_center
		var enter := G.circle_entry(a, b-a, T.CLAIM_RADIUS)
		if enter < 0:
			continue
		var leave := 1.0 - G.circle_entry(b, a-b, T.CLAIM_RADIUS)
		var begin := start + dt * float(seg.t0)
		var end := start + dt * float(seg.t1)
		_schedule("reward_near", lerpf(begin,end,enter), {"id":0, "until":lerpf(begin,end,leave)})


func _settle_reward(group: Array[Dictionary], at: float) -> void:
	for event: Dictionary in group:
		if event.kind == "reward_near":
			_reward_near_until = maxf(_reward_near_until, event.until)
	if failed or hp == 0 or at > _reward_near_until + T.TIME_EPS:
		return
	var id := mission.reward_id
	var expanding := id == "Capacity"
	if (expanding and max_hp == T.EXPANDED_HP) or (not expanding and hp == max_hp):
		return
	if mission.grid.spend_reward(id):
		var before := hp
		if expanding:
			_max_hp = T.EXPANDED_HP
		hp += 1
		_emit("function_claimed", at, {"function_id":id,"before":before,"hp":hp,"max_hp":max_hp})


func _mission_candidates(start: float, dt: float, path: Array) -> void:
	var end := start + dt
	# A deployment or external room entry can have changed real objectives.
	if mission.roster_sealed:
		_schedule("goals", start, {"id":0})
	if mission.deadline >= start - T.TIME_EPS and mission.deadline <= end:
		_schedule("deadline", mission.deadline, {"id":0})
	if mission.room == "R3" and mission.grid.source_active(mission.room) and mission.spread_period > T.TIME_EPS:
		while mission.next_spread <= end:
			_schedule("spread", maxf(start, mission.next_spread), {"id":0})
			mission.next_spread += mission.spread_period
	for seg: Dictionary in path:
		var begin: float = start + seg.t0 * dt
		var finish: float = start + seg.t1 * dt
		if finish <= begin:
			continue
		if mission.guard_running():
			_supply_candidates(seg.from, seg.to, begin, finish)
		for cell: Dictionary in mission.damage_cells:
			var center := Vector2(cell.center)
			var bounds := Rect2(center - Vector2(0.5, 0.5), Vector2.ONE)
			var span := Mission.clip(seg.from, seg.to, bounds)
			if span.is_empty():
				continue
			var position_at_entry: Vector3 = seg.from.lerp(seg.to, span[0])
			var velocity: Vector3 = (seg.to - seg.from) / (finish - begin)
			_schedule("danger", lerpf(begin, finish, span[0]), {
				"id":0, "target":str(cell.id, "/", cell.offset), "cell":cell,
				"amount":1, "end":lerpf(begin, finish, span[1]),
				"relative_velocity":-velocity, "player_position":position_at_entry,
				"player_velocity":velocity, "source_center":position_at_entry,
				"source_velocity":Vector3.ZERO, "initial_overlap_or_touch":span[0] == 0.0})


func _supply_candidates(a: Vector3, b: Vector3, begin: float, end: float) -> void:
	var span := Mission.clip(a, b, Mission.SUPPLY)
	var inside := not span.is_empty() and span[0] == 0.0 and span[1] > 0.0
	# The outgoing segment owns the right-hand rate at a shared endpoint.
	_supply_boundary(begin, inside)
	if not span.is_empty() and span[0] < span[1]:
		if span[0] > 0.0:
			_supply_boundary(lerpf(begin, end, span[0]), true)
		if span[1] < 1.0:
			_supply_boundary(lerpf(begin, end, span[1]), false)


func _supply_boundary(at: float, inside: bool) -> void:
	_supply_sequence += 1
	_schedule("supply", at, {"id":0, "target":str(_supply_sequence),
			"order":_supply_sequence, "inside":inside})


func _set_supply(inside: bool, at: float) -> void:
	if inside == mission.supply_active:
		return
	if resources != null:
		# Contacts within TIME_EPS form one instant; a previously settled
		# member may already have credited into this same instant.
		if not resources.set_supply(&"R5/node", Mission.SUPPLY_RATE if inside else 0.0, maxf(at, resources.clock)):
			return
	mission.supply_active = inside
	_emit("supply", at, {"active":inside})


func _settle_spread(group: Array[Dictionary]) -> void:
	for e: Dictionary in group:
		if e.kind == "spread" and mission.status == "active" and mission.grid.source_active(mission.room):
			var change: Dictionary = mission.grid.reinfect(mission.room)
			_emit("reinfection", e.at, {"change":change, "candidate":mission.d04})


func _settle_node(group: Array[Dictionary]) -> void:
	if mission.status != "active":
		return
	for e: Dictionary in group:
		if e.kind == "node_hit" and shots.has(e.id):
			mission.integrity = maxi(0, mission.integrity - 1)
			_emit("node_hit", e.at, {"id":e.id, "integrity":mission.integrity, "amount":1})
			_exit(e.id, e.at, "node_hit")


func _settle_mission(group: Array[Dictionary], at: float) -> void:
	if mission.status != "active":
		return
	var last_supply := {}
	var settled_at := at
	for e: Dictionary in group:
		settled_at = maxf(settled_at, e.at)
		if e.kind == "supply" and e.order > last_supply.get("order", 0):
			last_supply = e
	if mission.decide(settled_at, at + T.TIME_EPS, hp, targets):
		_set_supply(false, mission.terminal_at)
		for id: int in shots.keys():
			_exit(id, mission.terminal_at, "failure" if failed else "task_" + mission.status)
		_emit("mission_terminal", mission.terminal_at, {"status":mission.status,
				"room":mission.room, "reason":mission.reason, "integrity":mission.integrity})
	else:
		if mission.room == "B" and enemy_clock != null and enemy_clock.boss != null and enemy_clock.boss.settle_phase(settled_at):
			# A threshold replaces this clock, including any future old-phase
			# request already in the current sweep. Re-read all surviving clocks.
			_queue = _queue.filter(func(row): return row.kind != "enemy_due")
			_enemy_pending = false
			if not group.any(func(row): return row.kind == "enemy_due"):
				_schedule_enemy_action()
				_queue.sort_custom(func(a,b): return a.at < b.at)
		if mission.wave_index > 0 and mission.wave_index < mission.wave_total and mission.wave_cleared(targets):
			enemy_clock.deployment.begin_next_wave(settled_at, _player_at(settled_at))
		if not last_supply.is_empty():
			_set_supply(last_supply.inside, last_supply.at)
