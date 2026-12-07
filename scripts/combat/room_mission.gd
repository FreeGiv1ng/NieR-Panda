extends RefCounted

# Room-owned task conditions read the combat roster and world grid at the
# end of each absolute-time contact group. No observer can commit a task.
const GUARD_CENTER := Vector2(0, 4)
const GUARD_RADIUS := 0.75
const SUPPLY := Rect2(-6, 1, 12, 6)
const SUPPLY_RATE := 65.0
const GUARD_DURATION := 30.0
const Config := preload("res://scripts/world/infection_config.gd")

var room: String
var grid: RefCounted
var status := "active"
var terminal_at := -1.0
var reason := ""
var integrity := 6
var guard_started_at := 0.0
var deadline := INF
var next_spread := INF
var spread_period := 8.0 # First trial, no authored cadence in the room card.
var spread_warning := 1.0
var damage_cells: Array = []
var d04 := "A" # DEC-117. Only historical comparison fixtures select B.
var reward_id := ""
var reward_center := Vector2.ZERO
var node_first := false # Switchable same-contact trial, no final design choice.
var supply_active := false
var roster_sealed := false
var required := {}
var wave_index := 0
var wave_total := 0
var expected: Array[String] = []
var boss_final := false


func _init(card: String, world_grid: RefCounted, start := 0.0) -> void:
	room = card
	grid = world_grid
	for id: String in Config.FUNCTIONS:
		var row: Array = Config.FUNCTIONS[id]
		if row[0] in ["repair", "crystal"] and grid.function_room(id) == room:
			reward_id = id
			reward_center = Vector2(grid.zones[row[2]].center) if row[2] is String else Vector2(row[2])
			break
	status = grid.room_terminal(room)
	damage_cells = grid.floor_cells(room, 1, true)
	if status != "active":
		terminal_at = start
		return
	if room == "R5":
		start_guard_clock(start)
	elif room == "R3":
		next_spread = start + spread_period


func enroll(key: String, actual_targets: Dictionary) -> bool:
	if status != "active" or required.has(key) or not actual_targets.has(key):
		return false
	required[key] = true
	return true


func seal_roster() -> void:
	roster_sealed = true


func start_guard_clock(at: float) -> void:
	guard_started_at = at
	deadline = at + GUARD_DURATION


func guard_running() -> bool:
	return room == "R5" and status == "active" and (wave_total > 0 or is_finite(deadline))


func progress() -> float:
	return 100.0 * grid.progress(room)


func gate_open() -> bool:
	return status == "success"


# These objectives remain true after success. Further cleansing is legal.
func purification_goal_met() -> bool:
	if room == "R1":
		for id: String in ["A", "B", "C"]:
			if not grid.is_clean(room, id):
				return false
	if room == "R3":
		return progress() >= 80.0
	return true


func optional_state() -> Dictionary:
	if room == "R2":
		return {"damage_clean":grid.is_clean(room, "A"), "inertia_clean":grid.is_clean(room, "B")}
	return {}


func goals_completed(targets: Dictionary, hp_after: Dictionary = {}) -> bool:
	if room == "B":
		return boss_final and targets.has("PANDA CORE") and hp_after.get("PANDA CORE",targets["PANDA CORE"].hp) == 0
	if wave_total > 0:
		return wave_index == wave_total and wave_cleared(targets, hp_after)
	if room not in ["T1", "T2", "R1", "R2", "R3", "R4", "R6"] or not roster_sealed:
		return false
	return _required_dead(targets, hp_after) and purification_goal_met()


func wave_cleared(targets: Dictionary, hp_after: Dictionary = {}) -> bool:
	# A necessary body joins required only on a real safe birth. Even with
	# zero live bodies, every authored identity must have reached that point.
	return not expected.is_empty() and required.has_all(expected) and _required_dead(targets, hp_after)


func _required_dead(targets: Dictionary, hp_after: Dictionary) -> bool:
	for key: String in required:
		if not targets.has(key) or hp_after.get(key, targets[key].hp) > 0:
			return false
	return true


func decide(at: float, group_end: float, player_hp: int, targets: Dictionary) -> bool:
	if status != "active":
		return false
	if player_hp <= 0:
		reason = "player_dead"
	elif room == "R5" and integrity <= 0:
		reason = "node_destroyed"
	elif room == "R5" and wave_total > 0:
		if not goals_completed(targets):
			return false
		reason = "guard_waves_completed"
	elif room == "R5":
		if deadline > group_end:
			return false
		reason = "guard_completed"
		at = deadline
	else:
		if not goals_completed(targets):
			return false
		reason = "core_defeated" if boss_final and room == "B" else "goals_completed"
	status = "failure" if reason in ["player_dead", "node_destroyed"] else "success"
	terminal_at = at
	if room != "B":
		grid.set_terminal(room, status)
	return true


# Slab clipping in XZ. Use scalar doubles for time fractions, including
# isolated corner touches and paths that travel exactly along the boundary.
static func clip(a: Vector3, b: Vector3, rect: Rect2) -> PackedFloat64Array:
	var lo := 0.0
	var hi := 1.0
	for axis in [0, 2]:
		var origin := a[axis]
		var delta := b[axis] - origin
		var low := rect.position.x if axis == 0 else rect.position.y
		var high := rect.end.x if axis == 0 else rect.end.y
		if delta == 0.0:
			if origin < low or origin > high:
				return PackedFloat64Array()
		else:
			var t0 := (low - origin) / delta
			var t1 := (high - origin) / delta
			lo = maxf(lo, minf(t0, t1))
			hi = minf(hi, maxf(t0, t1))
			if hi < lo:
				return PackedFloat64Array()
	return PackedFloat64Array([lo, hi])


# Call at a closed combat boundary. The owner keeps the matching grid snapshot
# and reconstructs real combat targets first. No live actor or view is retained.
func export_state(at: float) -> Dictionary:
	var ids := required.keys()
	ids.sort()
	var state := {"room":room, "status":status, "reason":reason, "terminal_at":terminal_at,
		"deadline_left":maxf(0.0, deadline - at) if is_finite(deadline) else -1.0,
		"spread_left":maxf(0.0, next_spread - at) if is_finite(next_spread) else -1.0,
		"period":spread_period, "d04":d04, "node_first":node_first,
		"integrity":integrity, "sealed":roster_sealed, "required":ids}
	if wave_total > 0:
		state.wave_total = wave_total
		state.wave_index = wave_index
		if room == "R5":
			state.guard_started_at = guard_started_at
	return state


func restore_state(data: Dictionary, at: float, actual_targets: Dictionary) -> bool:
	if not is_finite(at) or data.get("room") != room or data.get("status") != grid.room_terminal(room):
		return false
	if supply_active or not data.get("required") is Array or not data.get("integrity") is int:
		return false
	for key in ["deadline_left","spread_left","period","terminal_at"]:
		if typeof(data.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(data[key]):
			return false
	if data.get("d04") not in ["A","B"] or not data.get("sealed") is bool or not data.get("node_first") is bool:
		return false
	if not data.get("reason") is String or data.integrity < 0 or data.integrity > 6 or data.period <= 0.0000001:
		return false
	if data.deadline_left < -1.0 or data.spread_left < -1.0:
		return false
	var waves: bool = data.has("wave_total") or data.has("wave_index")
	if waves:
		if room not in ["R5","R5-S"] or data.status != "success" or data.deadline_left != -1.0:
			return false
		if not is_same(data.get("wave_total"), 3 if room == "R5" else 2) or not is_same(data.get("wave_index"), data.wave_total):
			return false
		if room == "R5" and (typeof(data.get("guard_started_at")) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(data.guard_started_at) or data.guard_started_at < 0 or data.guard_started_at >= data.terminal_at):
			return false
	if data.status == "active":
		if (room == "R5") != (data.deadline_left >= 0.0):
			return false
		# Only an unsealed R3 preparation frame can have a dormant source clock.
		var dormant: bool = room == "R3" and not data.sealed and data.spread_left == -1.0
		if not dormant and (room == "R3") != (data.spread_left >= 0.0):
			return false
	if data.status == "active" and (data.terminal_at != -1.0 or not data.reason.is_empty()):
		return false
	var ids := {}
	for id in data.required:
		if not id is String or not actual_targets.has(id) or ids.has(id):
			return false
		ids[id] = true
	deadline = at + data.deadline_left if data.deadline_left >= 0.0 else INF
	next_spread = at + data.spread_left if data.spread_left >= 0.0 else INF
	spread_period = data.period
	required = ids
	roster_sealed = data.sealed
	status = data.status
	reason = data.reason
	terminal_at = data.terminal_at
	d04 = data.d04
	node_first = data.node_first
	integrity = data.integrity
	if waves:
		wave_total = data.wave_total
		wave_index = data.wave_index
		guard_started_at = data.get("guard_started_at", 0.0)
	return true
