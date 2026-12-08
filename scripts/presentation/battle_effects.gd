extends Node

const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const Mask := preload("res://assets/effects/p2_d/grid_mask.gd")
const Frames := preload("res://scripts/world/infection_config.gd")
const INK := Color("#404648")
const PAPER := Color("#e8e9da")
const CLEAN := Color("#70a797")
const ALERT := Color("#b54c38")
const LIMIT := 24

# Shape, count, colors, chip width, spread, lifetime, minimum spacing, priority.
const CUES := {
	"movement":[&"transfer", 4, PAPER, INK, 0.048, 0.10, 0.23, 0.14, 0],
	"shot":[&"dissolve", 4, PAPER, INK, 0.058, 0.22, 0.10, 0.08, 0],
	"hit":[&"dissolve", 6, PAPER, INK, 0.085, 0.32, 0.22, 0.035, 1],
	"block":[&"dissolve", 7, PAPER, Color("#8799a2"), 0.085, 0.45, 0.23, 0.05, 1],
	"cancel":[&"dissolve", 8, PAPER, CLEAN, 0.088, 0.47, 0.25, 0.035, 2],
	"damage":[&"dissolve", 13, ALERT, PAPER, 0.09, 0.72, 0.40, 0.0, 3],
	"spawn":[&"reconstruct", 10, INK, Color("#8c9796"), 0.10, 0.64, 0.41, 0.0, 1],
	"unshield":[&"dissolve", 12, PAPER, Color("#8799a2"), 0.11, 0.71, 0.40, 0.0, 2],
	"clean":[&"transfer", 5, CLEAN, PAPER, 0.095, 0.075, 0.35, 0.0, 1],
	"reinfect":[&"reconstruct", 8, INK, ALERT, 0.085, 0.35, 0.43, 0.0, 2],
	"checkpoint":[&"reconstruct", 18, PAPER, CLEAN, 0.14, 0.75, 0.66, 0.0, 3],
	"core":[&"dissolve", 16, PAPER, INK, 0.15, 1.35, 0.56, 0.0, 3],
	"incense_y":[&"extract", 9, Color("#ed7e24"), PAPER, 0.095, 0.29, 0.17, 0.0, 3],
	"incense_n":[&"extract", 9, Color("#8845cb"), PAPER, 0.095, 0.29, 0.17, 0.0, 3],
}

var flow
var session
var peak := 0
var played := {}
var _root: Node3D
var _age := 0.0
var _last := {}
var _clouds: Array[Dictionary] = []
var _death_pending := false
var _death_view: Node3D
var _death_mask: RefCounted
var _death_chips: Fragments
var _death_age := 0.0
var _scan_cycle := -INF
var _scan_bursts := 0


func setup(controller) -> void:
	flow = controller
	session = flow.session
	session.lifecycle.connect(_lifecycle)
	flow.resolved.connect(_recovery)


func _lifecycle(kind: StringName, _owner: int, _generation: int, _sequence: int, _step: int, _at: float) -> void:
	match kind:
		&"cleanup_started":
			_clear()
			if is_instance_valid(_root):
				_root.free()
			_root = null
		&"frame_entered":
			_clear()
		&"session_ready":
			_root = Node3D.new()
			_root.name = "BattleEffects"
			session.room.add_child(_root)
			session.combat.resolved.connect(_combat)
			_scan_cycle = -INF


func _clear() -> void:
	for entry in _clouds:
		entry.view.free()
	_clouds.clear()
	_last.clear()
	_death_pending = false
	_death_view = null
	_death_mask = null
	_death_chips = null


func _process(delta: float) -> void:
	if not is_instance_valid(_root) or not flow.modal.is_empty():
		return
	_age += delta
	if _death_pending:
		_start_death()
	if is_instance_valid(_death_view) and _death_age < 0.88:
		_death_age += delta
		var p := _death_age / 0.88
		_death_mask.set_progress(smoothstep(0.08, 0.70, p))
		var point := _death_view.global_position + Vector3.UP * 0.42
		_death_chips.sample(p, point, point)
	for entry in _clouds:
		if entry.view.visible:
			entry.view.sample((_age - entry.start) / entry.duration, entry.source, entry.destination)
	if session.suspended or not flow.failure_reason().is_empty():
		return
	var cleaner = session.room.get_node("Cleaner")
	var motion: Vector3 = cleaner.motion_velocity
	if motion.length_squared() > 28.0 and session.logic_seconds >= cleaner.dash_until:
		var point: Vector3 = cleaner.global_position + Vector3.UP * 0.19
		_cue("movement", point - motion.normalized() * 0.40, point - motion * 0.12)


func _cue(name: String, start: Vector3, end := Vector3.INF) -> void:
	var spec: Array = CUES[name]
	if _age < float(_last.get(name, -INF)) + spec[7]:
		return
	var entry := {}
	for existing in _clouds:
		if existing.name == name and not existing.view.visible:
			entry = existing
			break
	if entry.is_empty():
		if _clouds.size() >= LIMIT:
			var available := _clouds.find_custom(func(e): return not e.view.visible)
			if available == -1:
				available = _clouds.find_custom(func(e): return CUES[e.name][8] < spec[8])
			if available == -1:
				return
			_clouds[available].view.free()
			_clouds.remove_at(available)
		var view := Fragments.new()
		_root.add_child(view)
		view.configure(spec[0], spec[1], spec[2], spec[3], spec[4], spec[5], name.hash())
		entry = {"name":name, "view":view, "duration":spec[6]}
		_clouds.append(entry)
	entry.merge({"start":_age, "source":start, "destination":end if end.is_finite() else start}, true)
	entry.view.sample(0.01, entry.source, entry.destination)
	_last[name] = _age
	played[name] = played.get(name, 0) + 1
	peak = maxi(peak, _clouds.size())


func _combat(event: Dictionary) -> void:
	match event.type:
		"shot":
			if event.kind == "player":
				_cue("shot", event.position)
		"target_hit":
			_cue("hit" if event.amount > 0 else "block", event.position)
		"core_block":
			_cue("block", event.position)
		"cancel":
			_cue("cancel", event.position.lerp(event.other_position, 0.5))
		"damage":
			_cue("damage", _player_point() + Vector3.UP * 0.45)
		"death":
			_death_pending = true
		"infection_pulse":
			_cleanse(event.change)
		"reinfection":
			for id: String in event.change.changed:
				var point := _zone_point(id)
				if point.is_finite():
					_cue("reinfect", point, point)
		"boss_phase", "boss_unshielded":
			_cue("core", Vector3(0, 1.4, -2))
		"boss_action":
			_scan(event)


func _scan(event: Dictionary) -> void:
	if event.module != "B05" or event.shots.is_empty():
		return
	if _scan_cycle != event.cycle:
		_scan_cycle = event.cycle
		_scan_bursts = 0
	# Each response serves several committed rounds and never draws a new lane.
	if _scan_bursts % 4 == 0:
		for index in event.paths.size():
			var start: Vector3 = event.paths[index]
			_cue("incense_n" if index == 1 else "incense_y", start, start + event.direction * 0.72)
	_scan_bursts += 1


func _recovery(kind: StringName, generation: int, _at: float, _detail: Dictionary) -> void:
	if not is_instance_valid(_root) or generation != session.generation:
		return
	match kind:
		&"battle_started":
			for actor in session.deployment.actors.values():
				_cue("spawn", actor.global_position + Vector3.UP * 0.4)
			session.deployment.changed.connect(_deployment)
		&"checkpoint_committed":
			_cue("checkpoint", _player_point() + Vector3.UP * 0.32)


func _deployment(event: Dictionary) -> void:
	if event.type == "activated":
		_cue("spawn", event.point + Vector3.UP * 0.4)
	elif event.type == "unprotect":
		var target: Dictionary = session.combat.targets.get(event.key, {})
		if not target.is_empty():
			_cue("unshield", target.point + Vector3.UP * 0.43)


func _cleanse(change: Dictionary) -> void:
	var linked := {}
	for parent in change.changed:
		for child in Frames.CHILDREN.get(parent, []):
			if child in change.changed:
				linked[child] = parent
	for id: String in change.changed:
		var point := _zone_point(id)
		if not point.is_finite():
			continue
		if linked.has(id):
			var source := _zone_point(linked[id])
			if source.is_finite():
				_cue("clean", source, point)
		var offsets: Array = change.removed.get(id, [])
		for i in mini(4, offsets.size()):
			var offset: Vector2i = offsets[floori(i * offsets.size() / float(mini(4, offsets.size())))]
			var cell := point + Vector3(offset.x, 0.0, offset.y)
			_cue("clean", cell, cell + Vector3.UP * 0.27)


func _zone_point(id: String) -> Vector3:
	var zone: Dictionary = session.grid.zones[id]
	var room: String = str(session.card)
	if Frames.FRAMES[room][0] != Frames.FRAMES[zone.room][0]:
		return Vector3.INF
	var center: Vector2i = zone.center
	return session.room.to_global(Frames.origin(zone.room) - Frames.origin(room) + Vector3(center.x, 0.09, center.y))


func _player_point() -> Vector3:
	return session.room.get_node("Cleaner").global_position


func _start_death() -> void:
	_death_pending = false
	_death_age = 0.0
	_death_view = session.room.get_node("Cleaner/Model")
	_death_mask = Mask.new()
	_death_mask.bind(_death_view)
	_death_chips = Fragments.new()
	_root.add_child(_death_chips)
	_death_chips.configure(&"dissolve", 42, PAPER, INK, 0.115, 1.65, 461)
	played["cleaner_death"] = played.get("cleaner_death", 0) + 1
