extends RefCounted

const Config := preload("res://scripts/world/infection_config.gd")
const T := preload("res://scripts/combat/tuning.gd")
const Geometry := preload("res://scripts/combat/geometry.gd")
const DAMAGE := Config.DAMAGE
const INERTIA := Config.INERTIA

var zones := {} # stable ID -> immutable local definition and original offsets
var revision := 0
var configuration_error := ""
var capacity_content_enabled := true
var side_capacity := false
var implicit_checkpoint_skips := false
var _state := {} # stable ID -> remaining offsets and anchor flag
var _children := {}
var _terminals := {}
var _spent := {}
var _checkpoints := {}
var _story_complete := false
var _floor_cache := {}


func _init() -> void:
	configure(Config.REGIONS, Config.CHILDREN)


func configure(rows: Array, edges: Dictionary) -> bool:
	configuration_error = Config.validate(rows,edges)
	if not configuration_error.is_empty():
		return false
	for parent in edges:
		if "B.ROOT" in edges[parent]:
			configuration_error = "boss root cannot be a child"
			return false
	zones.clear()
	_state.clear()
	_terminals.clear()
	_spent.clear()
	_checkpoints.clear()
	_story_complete = false
	_children = edges.duplicate(true)
	for row in rows:
		var id: String = row[0]
		var original := Config.template(row[2])
		zones[id] = {"room":id.get_slice(".",0), "center":row[1], "original":original, "kind":row[3]}
		_state[id] = {"infected":true, "remaining":original.duplicate()}
	_changed()
	return true


func _changed() -> void:
	revision += 1
	_floor_cache.clear()


# REST.F remains the save identity. A campaign installs the branch layout
# before constructing its mission and views, including on a fresh-process retry.
func set_capacity_layout(use_branch: bool) -> void:
	side_capacity = use_branch
	if zones.has("REST.F"):
		zones["REST.F"].room = "R5-S" if use_branch else "REST"


func function_room(id: String) -> String:
	if id in Config.SHOULD:
		return zones["REST.F"].room
	return Config.FUNCTIONS[id][1]


func infected(id: String) -> bool:
	return _state.has(id) and _state[id].infected


func is_clean(room: String, obj: String) -> bool:
	var id := room + "." + obj
	return _state.has(id) and not _state[id].infected


func remaining(id: String) -> Array:
	return _state[id].remaining.duplicate() if _state.has(id) else []


func room_terminal(room: String) -> String:
	return _terminals.get(room,"active")


func set_terminal(room: String, status: String) -> void:
	if Config.FRAMES.has(room) and room_terminal(room) == "active" and status in ["success","failure"]:
		_terminals[room] = status
		_changed()


func source_active(room: String) -> bool:
	return room == "R3" and room_terminal(room) == "active" and infected("R3.S")


func progress(room: String) -> float:
	var keys := ["A","B","C","D","E"] if room == "R3" else ["A","B","C"]
	if room not in ["R1","R3"]:
		return 0.0
	var clean := 0
	for obj in keys:
		if is_clean(room,obj):
			clean += 1
	return float(clean) / keys.size()


# The caller supplies a paid pulse in its room frame. Sector membership and
# relative origins are the only spatial filter; closed doors are transparent.
func pulse(room: String, center: Vector3, radius: float = T.PULSE_RADIUS) -> Dictionary:
	var event := {"direct":[], "visited":[], "changed":[], "removed":{}}
	if not Config.FRAMES.has(room) or not center.is_finite() or not is_finite(radius) or radius < 0:
		return event
	var from: Array = Config.FRAMES[room]
	var origin := Config.origin(room)
	var within := (radius + Geometry.EPS) * (radius + Geometry.EPS)
	for id: String in zones:
		var zone: Dictionary = zones[id]
		var to: Array = Config.FRAMES[zone.room]
		if id == "REST.F" and (not capacity_content_enabled or (side_capacity and room_terminal("R5-S") != "success")):
			continue
		if from[0] != to[0] or id == "B.ROOT":
			continue
		var other := Config.origin(zone.room)
		var local := Vector2(center.x + origin.x - other.x, center.z + origin.z - other.z) - Vector2(zone.center)
		if local.length_squared() <= within:
			event.direct.append(id)
			continue
		var keep := []
		var removed := []
		for offset: Vector2i in _state[id].remaining:
			if local.distance_squared_to(Vector2(offset)) <= within:
				removed.append(offset)
			else:
				keep.append(offset)
		if not removed.is_empty():
			_state[id].remaining = keep
			event.removed[id] = removed
			event.changed.append(id)
	_propagate(event.direct,event)
	if not event.changed.is_empty():
		_changed()
	return event


# This entry has no production caller until the Boss victory transaction exists.
# Tests invoke it explicitly to exercise traversal through unloaded rooms.
func release_root_after_victory() -> Dictionary:
	var event := {"direct":["B.ROOT"], "visited":[], "changed":[], "removed":{}}
	if _state.has("B.ROOT"):
		_propagate(event.direct,event)
		if not event.changed.is_empty():
			_changed()
	return event


func _propagate(start: Array, event: Dictionary) -> void:
	var queue := start.duplicate()
	var seen := {}
	var i := 0
	while i < queue.size():
		var id: String = queue[i]
		i += 1
		if seen.has(id):
			continue
		seen[id] = true
		event.visited.append(id)
		var state: Dictionary = _state[id]
		if state.infected or not state.remaining.is_empty():
			state.infected = false
			if not event.changed.has(id):
				event.changed.append(id)
			if not event.removed.has(id):
				event.removed[id] = []
			event.removed[id].append_array(state.remaining)
			state.remaining = []
		queue.append_array(_children.get(id,[]))


func reinfect(room: String = "R3") -> Dictionary:
	var event := {"changed":[], "restored":{}}
	if not source_active(room):
		return event
	for id: String in Config.SOURCE_TARGETS:
		if not _state.has(id):
			continue
		var original: Array = zones[id].original
		var state: Dictionary = _state[id]
		if not state.infected or state.remaining.size() != original.size():
			event.changed.append(id)
			event.restored[id] = original.size() - state.remaining.size()
			state.remaining = original.duplicate()
			state.infected = true
	if not event.changed.is_empty():
		_changed()
	return event


func floor_cells(room: String, mask: int, original: bool = false) -> Array:
	var cache_key := "%s/%d/%d" % [room,mask,int(original)]
	if _floor_cache.has(cache_key):
		return _floor_cache[cache_key]
	var result := []
	if original or room_terminal(room) == "active":
		for id: String in zones:
			var zone: Dictionary = zones[id]
			if zone.room != room or (int(zone.kind) & mask) == 0:
				continue
			var offsets: Array = zone.original if original else _state[id].remaining
			for offset: Vector2i in offsets:
				result.append({"id":id,"center":Vector2i(zone.center)+offset,"offset":offset,"kind":zone.kind})
	_floor_cache[cache_key] = result
	return result


func floor_at(room: String, point: Vector3) -> int:
	var mask := 0
	for cell: Dictionary in floor_cells(room,DAMAGE | INERTIA):
		if absf(point.x-cell.center.x) <= 0.5 and absf(point.z-cell.center.y) <= 0.5:
			mask |= int(cell.kind)
	return mask


# Clip the continuously moving logical center against a closed unit square.
# A zero-width intersection at its corner is a valid instant of contact.
static func cell_interval(a: Vector3, b: Vector3, center: Vector2i) -> Vector2:
	var bounds := Vector2(0,1)
	for axis in [0,2]:
		var c := float(center.x if axis == 0 else center.y)
		var d: float = b[axis] - a[axis]
		if d == 0.0:
			if absf(a[axis]-c) > 0.5:
				return Vector2(-1,-1)
		else:
			var p: float = (c-0.5-a[axis])/d
			var q: float = (c+0.5-a[axis])/d
			bounds.x = maxf(bounds.x,minf(p,q))
			bounds.y = minf(bounds.y,maxf(p,q))
			if bounds.x > bounds.y:
				return Vector2(-1,-1)
	return bounds


func floor_intervals(room: String, a: Vector3, b: Vector3, mask: int, original: bool = false) -> Array:
	var windows := []
	for cell: Dictionary in floor_cells(room,mask,original):
		var hit := cell_interval(a,b,cell.center)
		if hit.x >= 0:
			windows.append(hit)
	windows.sort()
	var merged := []
	for hit: Vector2 in windows:
		if merged.is_empty() or hit.x > merged.back().y:
			merged.append(hit)
		else:
			merged[-1] = Vector2(merged.back().x, maxf(merged.back().y,hit.y))
	return merged


# P3-F can query eligibility separately from proximity, HP and the eventual
# one-time transaction. This module does not grant life or create save data.
func function_state(id: String) -> String:
	if not Config.FUNCTIONS.has(id):
		return ""
	var row: Array = Config.FUNCTIONS[id]
	match row[0]:
		"file":
			var anchor: String = row[2]
			if not infected(anchor):
				return "cleansed"
			if _state[anchor].remaining.size() < zones[anchor].original.size():
				return "partial"
			return "infected"
		"repair":
			if _spent.has(id):
				return "spent"
			if infected(row[2]):
				return "infected"
			return "ready" if room_terminal(Config.UPSTREAM[id]) == "success" else "conditional"
		"crystal":
			if _spent.has(id):
				return "spent"
			if side_capacity and room_terminal("R5-S") != "success":
				return "locked"
			return "locked" if not capacity_content_enabled or infected("REST.F") else "ready"
		"checkpoint":
			return _checkpoints.get(id,"ready")
		"portal":
			return "ready" if access_ready(id) else "locked"
		"guardian":
			return "stable" if room_terminal("R5") == "success" else "intact"
	return ""


func access_ready(destination: String) -> bool:
	match destination:
		"P-01": return _story_complete and function_state("CP-01") == "active"
		"P-02":
			return room_terminal("R3") == "success" if implicit_checkpoint_skips else function_state("CP-02") in ["active","skipped"]
		"P-03": return room_terminal("R6") == "success"
		"R6":
			return room_terminal("R5") == "success" and (implicit_checkpoint_skips or function_state("CP-03") in ["active","skipped"])
		"B": return function_state("CP-BOSS") == "active"
	return false


func spend_reward(id: String) -> bool:
	if id not in ["H-01","H-02","H-03","Capacity"] or function_state(id) != "ready":
		return false
	_spent[id] = true
	_changed()
	return true


func mark_story_complete() -> void:
	if not _story_complete:
		_story_complete = true
		_changed()


func story_complete() -> bool:
	return _story_complete


func mark_checkpoint(id: String, status: String) -> bool:
	if not Config.FUNCTIONS.has(id) or Config.FUNCTIONS[id][0] != "checkpoint" or _checkpoints.has(id):
		return false
	if status != "active" and not (status == "skipped" and id in ["CP-02","CP-03"]):
		return false
	_checkpoints[id] = status
	_changed()
	return true


func snapshot() -> Dictionary:
	return {"version":1,"zones":_state.duplicate(true),"terminals":_terminals.duplicate(),
		"spent":_spent.duplicate(),"checkpoints":_checkpoints.duplicate(),"story_complete":_story_complete}


# Typed in-memory snapshot. Validate the entire candidate before replacing any
# state so a foreign layout or a malformed checkpoint cannot partially load.
func restore(data: Dictionary) -> bool:
	if data.get("version") != 1 or typeof(data.get("story_complete")) != TYPE_BOOL:
		return false
	for key in ["zones","terminals","spent","checkpoints"]:
		if not data.get(key) is Dictionary:
			return false
	if data.zones.size() != zones.size():
		return false
	for id in zones:
		var record = data.zones.get(id)
		if not record is Dictionary or not record.get("remaining") is Array or typeof(record.get("infected")) != TYPE_BOOL:
			return false
		var seen := {}
		for offset in record.remaining:
			if not offset is Vector2i or offset not in zones[id].original or seen.has(offset):
				return false
			seen[offset] = true
		if not zones[id].original.is_empty() and (record.infected != seen.has(Vector2i.ZERO) or (not record.infected and not seen.is_empty())):
			return false
	for room in data.terminals:
		if not Config.FRAMES.has(room) or data.terminals[room] not in ["success","failure"]:
			return false
	for id in data.spent:
		if id not in ["H-01","H-02","H-03","Capacity"] or not is_same(data.spent[id],true):
			return false
	for id in data.checkpoints:
		if not Config.FUNCTIONS.has(id) or Config.FUNCTIONS[id][0] != "checkpoint":
			return false
		if data.checkpoints[id] not in (["active","skipped"] if id in ["CP-02","CP-03"] else ["active"]):
			return false
	_state = data.zones.duplicate(true)
	_terminals = data.terminals.duplicate()
	_spent = data.spent.duplicate()
	_checkpoints = data.checkpoints.duplicate()
	_story_complete = data.story_complete
	_changed()
	return true
