extends RefCounted

## One installation per room generation. Only the session advances deadlines.
const Actor := preload("res://scripts/enemies/enemy_actor.gd")
const Catalog := preload("res://scripts/enemies/enemy_catalog.gd")
const WarningView := preload("res://scripts/enemies/spawn_warning.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
const T := preload("res://scripts/combat/tuning.gd")
const PLAYER_CLEARANCE := 0.75
const RETRY_INTERVAL := 0.25
const MAX_PENDING := 32
const COPY_PREFIX := "@copy/"
const ORDINARY := ["N01","N02","N03","N03-R","N04","N04-S"]

signal changed(event: Dictionary)

var actors := {}
var sources := {}
var pending := {}
var room_count := 0
var room_budget := 2
var generation := -1
var _session
var _installed := false
var _closed := false
var _wave_keys := {}
var _wave_total_limit := -1
var _wave_live_limit := -1
var _markers := {}
var _sequence: Array = []
var _sequence_warning := 0.0


func setup(session, budget := 2) -> bool:
	if _session != null or _closed or not session.active() or budget < 0:
		return false
	_session = session
	room_budget = budget
	generation = session.generation
	session.combat.resolved.connect(_resolved)
	return true


func _active() -> bool:
	return not _closed and is_instance_valid(_session) and _session.generation == generation and _session.active() and not _session.combat.failed and _session.mission.status == "active"


func install(initial: Array, protections := {}, copy_sources := {}) -> bool:
	if not _active() or _installed or _session.mission.roster_sealed:
		return false
	var selected := {}
	var player: Vector3 = _session.room.get_node("Cleaner").position
	var at: float = _session.logic_seconds
	for row in initial:
		if not _valid_row(row):
			return false
		var key: String = row.key
		var radius: float = Catalog.config(row.kind,row.get("overrides",{})).safety_radius
		if selected.has(key) or _session.combat.targets.has(key):
			return false
		var points: Array = row.get("points",[row.get("point",Vector3.INF)])
		var found := false
		for point in points:
			if point is Vector3 and safe_point(point,radius,player,"",selected):
				selected[key] = {"point":point,"radius":radius,"kind":row.kind}
				found = true
				break
		if not found:
			return false
	for key in protections:
		var src = protections[key]
		if not src is String or not selected.has(key) or not selected.has(src):
			return false
		if selected[src].kind != "S-V02" or selected[key].kind in ["N04-S","S-V02"]:
			return false
	for key in copy_sources:
		if not selected.has(key) or selected[key].kind != "S-V01" or not _valid_source(copy_sources[key]):
			return false
	for row: Dictionary in initial:
		if not _activate(row,selected[row.key].point,at):
			for key in actors.keys():
				_session.combat.targets.erase(key)
				_session.mission.required.erase(key)
				actors[key].free()
			actors.clear()
			return false
	for key: String in protections:
		var target: Dictionary = _session.combat.targets[key]
		target.protector = protections[key]
		target.protection = "ordinary"
		_event("protect",key,at,{"source":target.protector})
	for key: String in copy_sources:
		_install_source(key, copy_sources[key], at)
	_installed = true
	_session.mission.seal_roster()
	for actor in actors.values():
		actor.sync(at)
	return true


func _valid_row(row) -> bool:
	if not row is Dictionary or not row.get("key") is String or not row.get("kind") is String:
		return false
	if row.key.is_empty() or row.key.begins_with(COPY_PREFIX) or not row.get("overrides",{}) is Dictionary:
		return false
	if row.has("points") and not _valid_points(row.points):
		return false
	return row.get("required",true) is bool and not Catalog.config(row.kind,row.get("overrides",{})).is_empty()


func _valid_points(points) -> bool:
	if not points is Array or points.is_empty():
		return false
	for p in points:
		if not p is Vector3 or not p.is_finite() or p.y != 0:
			return false
	return true


func _positive(value, allow_zero := false) -> bool:
	return (value is int or value is float) and is_finite(value) and (value > 0 or (allow_zero and value == 0))


func _valid_source(def) -> bool:
	if not def is Dictionary or not _valid_points(def.get("points")) or def.get("child_kind","N04") not in ORDINARY:
		return false
	for field in def:
		if field not in ["points","child_kind","child_hp","required","total","live","first","warning","interval"]:
			return false
	if def.has("child_hp") and (not def.child_hp is int or def.child_hp < 1):
		return false
	if not def.get("total",2) is int or not def.get("live",2) is int or def.get("total",2) < 0 or def.get("live",2) < 0:
		return false
	if not def.get("required",true) is bool or not _positive(def.get("first",2.0),true):
		return false
	return _positive(def.get("warning",1.15)) and _positive(def.get("interval",4.0)) and def.get("interval",4.0) >= 1.0/60.0 and def.get("warning",1.15) > T.TIME_EPS


## Shared footprint check, including other subsystems' registered live targets.
func safe_point(p: Vector3, radius: float, player: Vector3, ignore := "", selected := {}, at := INF) -> bool:
	if not _active() or not p.is_finite() or not player.is_finite() or p.y != 0 or not is_finite(radius) or radius <= 0:
		return false
	var room = _session.room
	var xz := Vector2(p.x,p.z)
	if absf(p.x) + radius >= room.clear_columns * 0.5 or absf(p.z) + radius >= room.clear_rows * 0.5:
		return false
	if xz.distance_to(Vector2(player.x,player.z)) <= radius + room.get_node("Cleaner").movement_radius + PLAYER_CLEARANCE:
		return false
	if _session.mission.room == "R5" and xz.distance_to(Mission.GUARD_CENTER) <= radius + Mission.GUARD_RADIUS:
		return false
	for wall: Dictionary in _session.combat.walls:
		var poly: PackedVector2Array = wall.polygon
		if Geometry2D.is_point_in_polygon(xz,poly):
			return false
		for i in poly.size():
			if xz.distance_to(Geometry2D.get_closest_point_to_segment(xz,poly[i],poly[(i+1)%poly.size()])) <= radius:
				return false
	for key: String in _session.combat.targets:
		var t: Dictionary = _session.combat.targets[key]
		var other_radius: float = actors[key].cfg.safety_radius if actors.has(key) else t.radius
		var position: Vector3 = _session.combat.target_pose_at(key,at).origin if is_finite(at) else t.pose.origin
		if t.hp > 0 and _overlap(p,radius,position,other_radius):
			return false
	for t: Dictionary in selected.values():
		if _overlap(p,radius,t.point,t.radius):
			return false
	for req: Dictionary in pending.values():
		if req.id != ignore and req.state == "warning" and _overlap(p,radius,req.point,req.radius):
			return false
	return true


func _overlap(a: Vector3, ar: float, b: Vector3, br: float) -> bool:
	return Vector2(a.x-b.x,a.z-b.z).length() <= ar+br


func _activate(row: Dictionary, point: Vector3, at: float) -> bool:
	var actor := Actor.new()
	_session.room.add_child(actor)
	if not actor.setup(_session.combat,row.key,row.kind,point,at,row.get("overrides",{})):
		actor.free()
		return false
	if row.get("required",true) and not _session.mission.enroll(row.key,_session.combat.targets):
		_session.combat.targets.erase(row.key)
		actor.free()
		return false
	actors[row.key] = actor
	if not _sequence.is_empty() and row.has("protector"):
		var body: Dictionary = _session.combat.targets[row.key]
		body.protector = row.protector
		body.protection = "ordinary"
	if not _sequence.is_empty() and row.has("source"):
		_install_source(row.key, row.source, at)
	_event("activated",row.key,at,{"kind":row.kind,"point":point,"required":row.get("required",true)})
	return true


func _install_source(key: String, settings: Dictionary, at: float) -> void:
	var def := settings.duplicate(true)
	def.merge({"child_kind":"N04","required":true,"total":2,"live":2,"interval":4.0,"first":2.0,"warning":1.15})
	def.created = 0
	def.sequence = 0
	def.children = {}
	def.next = at + def.first
	sources[key] = def


func begin_sequence(batches: Array, live: int, warning: float, at: float, player: Vector3) -> void:
	_sequence = batches
	_sequence_warning = warning
	_wave_live_limit = live
	_session.mission.wave_total = batches.size()
	begin_next_wave(at, player)


func begin_next_wave(at: float, player: Vector3) -> void:
	var mission = _session.mission
	var batch: Array = _sequence[mission.wave_index]
	mission.wave_index += 1
	mission.expected.clear()
	for row: Dictionary in batch:
		mission.expected.append(row.key)
		# Required identities keep their reservation until safe or task failure.
		_reserve(row, row.points, "", at, _sequence_warning, INF, at)
	_event("wave_started",mission.room,at,{"wave":mission.wave_index,"expected":mission.expected.duplicate()})
	advance(at, player)


## An authored finite wave consumes its identity even on expiry. A warning
## holds one live slot until it is lost, cancelled, or becomes an actual actor.
func limit_waves(total: int, live: int) -> bool:
	if not _active() or not _installed or not _wave_keys.is_empty() or total < 0 or live < 0 or live > total:
		return false
	_wave_total_limit = total
	_wave_live_limit = live
	return true


func _wave_slot_free(exclude: String) -> bool:
	if _wave_live_limit < 0:
		return true
	var used := 0
	if not _sequence.is_empty():
		for key: String in actors:
			if _session.combat.targets[key].hp > 0:
				used += 1
		for key: String in pending:
			if key != exclude and pending[key].state == "warning":
				used += 1
		return used < _wave_live_limit
	if pending.has(exclude) and pending[exclude].source != "":
		return true
	for id: String in _wave_keys:
		if actors.has(id) and _session.combat.targets[id].hp > 0:
			used += 1
		elif id != exclude and pending.has(id) and pending[id].state == "warning":
			used += 1
	return used < _wave_live_limit


## Bounded single-use wave identity. Copies additionally hold one budget slot.
func request_wave(row: Dictionary, points: Array, at: float, warning := 1.15, wait_limit := 2.5, requested_at := NAN) -> bool:
	if not _sequence.is_empty():
		return false
	if not _installed or not _active() or not _valid_row(row) or not _valid_points(points):
		return false
	var necessary_boss_source: bool = wait_limit == INF and _session.mission.room == "B" and row.key == "B.protector" and row.kind == "S-V02"
	var earliest: float = _session.logic_seconds - T.TIME_EPS if necessary_boss_source else _session.logic_seconds
	if is_nan(requested_at):
		requested_at = _session.logic_seconds
	if not is_finite(requested_at) or requested_at < _session.logic_seconds - T.TIME_EPS or requested_at > at + T.TIME_EPS:
		return false
	if not _positive(warning) or warning <= T.TIME_EPS or (not necessary_boss_source and not _positive(wait_limit,true)) or not is_finite(at) or at < earliest:
		return false
	var last_start := at + wait_limit
	if not necessary_boss_source and (not is_finite(last_start + warning) or last_start + warning <= last_start):
		return false
	if _wave_total_limit >= 0 and _wave_keys.size() >= _wave_total_limit:
		return false
	if _wave_keys.has(row.key) or _session.combat.targets.has(row.key) or pending.size() >= MAX_PENDING:
		return false
	_wave_keys[row.key] = true
	_reserve(row,points,"",at,warning,last_start,requested_at)
	return true


func _reserve(row: Dictionary, points: Array, source: String, due: float, warning: float, last_start: float, requested_at: float) -> void:
	var cfg: Dictionary = Catalog.config(row.kind,row.get("overrides",{}))
	pending[row.key] = {"id":row.key,"row":row.duplicate(true),"points":points.duplicate(),
			"radius":cfg.safety_radius,"source":source,"state":"reserved","point":Vector3.ZERO,
			"warning":warning,"due":due,"last_start":last_start}
	_event("reserved",row.key,requested_at,{"source":source,"due":due})


func next_due() -> float:
	if not _installed or not _active():
		return INF
	var due := INF
	for req: Dictionary in pending.values():
		due = minf(due,req.due)
	for src: Dictionary in sources.values():
		due = minf(due,src.next)
	return due


func _holds(source := "") -> int:
	var held := 0
	for req: Dictionary in pending.values():
		if req.source != "" and (source == "" or req.source == source):
			held += 1
	return held


func advance(at: float, player: Vector3) -> void:
	if not _installed or not _active():
		return
	for key: String in sources:
		var src: Dictionary = sources[key]
		if src.next > at:
			continue
		src.next = at + src.interval
		if src.created >= src.total or src.live == 0 or room_count >= room_budget or _session.combat.targets[key].hp <= 0:
			src.next = INF
			continue
		if _holds(key) != 0 or src.children.size() >= src.live or room_count + _holds() >= room_budget or pending.size() >= MAX_PENDING:
			continue
		src.sequence += 1
		var child := "%s%s/%d" % [COPY_PREFIX,key,src.sequence]
		var row := {"key":child,"kind":src.child_kind,"required":src.required}
		if src.has("child_hp"):
			row.overrides = {"hp":src.child_hp}
		_reserve(row,src.points,key,at,src.warning,INF,at)
	for key: String in pending.keys():
		var req: Dictionary = pending[key]
		if req.due > at:
			continue
		if req.state == "warning":
			if _wave_slot_free(key) and safe_point(req.point,req.radius,player,key,{},at):
				_remove_marker(key)
				pending.erase(key)
				if _activate(req.row,req.point,at):
					if req.source != "":
						var src: Dictionary = sources[req.source]
						src.created += 1
						src.children[key] = true
						room_count += 1
						_event("copy_committed",key,at,{"source":req.source,"created":src.created,"alive":src.children.size(),"room_count":room_count})
				else:
					_event("cancelled",key,at,{"source":req.source,"reason":"registration_failed"})
				continue
			_remove_marker(key)
			req.state = "reserved"
			_event("point_lost",key,at,{"point":req.point})
		if at > req.last_start:
			cancel(key,at,"expired")
			continue
		var chosen := false
		for p: Vector3 in req.points:
			if not _wave_slot_free(key):
				break
			if safe_point(p,req.radius,player,key,{},at):
				req.point = p
				req.state = "warning"
				req.due = at + req.warning
				var marker := WarningView.new()
				_session.room.add_child(marker)
				marker.setup(p,req.radius,key.hash())
				_markers[key] = marker
				_event("warning",key,at,{"point":p,"due":req.due,"source":req.source})
				chosen = true
				break
		if not chosen:
			if at >= req.last_start:
				cancel(key,at,"expired")
				continue
			if req.state != "waiting":
				_event("waiting",key,at,{"source":req.source})
			req.state = "waiting"
			req.due = minf(req.last_start,at + RETRY_INTERVAL)


func cancel(key: String, at: float, reason := "cancelled") -> bool:
	if not pending.has(key):
		return false
	var source: String = pending[key].source
	_remove_marker(key)
	pending.erase(key)
	_event("cancelled",key,at,{"source":source,"reason":reason})
	return true


func sync_views(at: float) -> void:
	for key: String in _markers:
		var req: Dictionary = pending[key]
		_markers[key].sample(1.0-(req.due-at)/req.warning)


func _remove_marker(key: String) -> void:
	if _markers.has(key):
		_markers[key].free()
		_markers.erase(key)


func _resolved(event: Dictionary) -> void:
	var key: String = event.get("target","")
	if actors.has(key):
		actors[key].on_combat(event)
	if event.type == "target_death":
		if sources.has(key):
			sources[key].next = INF
			for id: String in pending.keys():
				if pending[id].source == key:
					cancel(id,event.time,"source_dead")
		for source: String in sources:
			if sources[source].children.erase(key):
				_event("copy_exited",key,event.time,{"source":source,"alive":sources[source].children.size(),"room_count":room_count})
		for target: String in actors:
			if _session.combat.targets[target].protector == key:
				# Keep the source identity for CombatWorld's simultaneous group.
				_event("unprotect",target,event.time,{"source":key})
	elif event.type == "mission_terminal":
		for id: String in pending.keys():
			cancel(id,event.time,"mission_"+event.status)
		if event.status == "success":
			# Retire surviving optional actors without inventing combat deaths.
			# Keep targets/HP and mission.required as the settled room record.
			for src: Dictionary in sources.values():
				src.next = INF
				src.children.clear()
			for id: String in actors.keys():
				var target: Dictionary = _session.combat.targets[id]
				if target.hp > 0:
					actors[id].free()
					actors.erase(id)
					_event("retired",id,event.time,{"reason":"mission_success","hp":target.hp,
							"source":target.protector})


func snapshot() -> Dictionary:
	var copy_state := {}
	for key: String in sources:
		var src: Dictionary = sources[key]
		copy_state[key] = {"created":src.created,"children":src.children.keys(),"next":src.next if is_finite(src.next) else -1.0,
				"total":src.total,"live":src.live}
	var queue := {}
	for key: String in pending:
		var req: Dictionary = pending[key]
		queue[key] = {"id":key,"state":req.state,"point":req.point,"due":req.due,"source":req.source}
	return {"generation":generation,"room_count":room_count,"room_budget":room_budget,
			"sources":copy_state,"pending":queue,"actors":actors.keys()}


func _event(type: String, key: String, at: float, fields := {}) -> void:
	fields.merge({"type":type,"key":key,"generation":generation,"time":at})
	changed.emit(fields)


func close(at: float) -> void:
	if _closed:
		return
	_closed = true
	for key: String in pending.keys():
		cancel(key,at,"session_exit")
	if is_instance_valid(_session) and is_instance_valid(_session.combat):
		_session.combat.resolved.disconnect(_resolved)
	for actor in actors.values():
		if is_instance_valid(actor):
			actor.free()
	actors.clear()
	sources.clear()
	_wave_keys.clear()
	room_count = 0
	_session = null
