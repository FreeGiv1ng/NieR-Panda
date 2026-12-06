extends RefCounted

# Local visual samples in integer XZ grid coordinates. Counts name the five
# templates; the radius selects cell centres, never a clipped circle mesh.
const RADII := {5: 1.4, 13: 2.0, 21: 2.4, 29: 3.0, 37: 3.4}
const PULSE_RADIUS := 4.5
const NORMAL := 0
const DAMAGE := 1
const INERTIA := 2
const LAYOUT := {
	"R1": [["A", -4, 1, 5, NORMAL], ["B", 5, -3, 5, NORMAL], ["C", -5, -3, 5, NORMAL]],
	"R2": [["A", -4, 0, 29, DAMAGE], ["B", 4, 1, 21, INERTIA]],
	"R3": [["A", -7, -5, 21, NORMAL], ["B", 7, -5, 21, NORMAL], ["C", -7, 0, 13, NORMAL],
		["D", 6, 3, 21, INERTIA], ["E", -6, 3, 5, NORMAL], ["S", 0, -5, 0, NORMAL]],
	"R6": [["A", -4, 3, 21, INERTIA]],
	"B": [["A", -6, 3, 29, DAMAGE], ["B", 6, 3, 29, INERTIA]],
	"TEST": [["A", 0, 0, 5, NORMAL]],
}
const DEPENDENCIES := {"R1": {"B": ["C"]}, "R3": {"S": ["A", "B"], "A": ["C"]}}
const SOURCE_TARGETS := ["A", "B", "C"]

var room := ""
var data := {}
var layout: Array[Dictionary] = []


static func cells(template_count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if template_count == 0:
		return result
	var r: float = RADII[template_count]
	var span := floori(r)
	for z in range(-span, span + 1):
		for x in range(-span, span + 1):
			if x * x + z * z <= r * r:
				result.append(Vector2i(x, z))
	return result


static func zones(room_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Array in LAYOUT[room_id]:
		result.append({"id": row[0], "center": Vector2i(row[1], row[2]), "template": row[3],
			"kind": row[4], "source": row[0] == "S"})
	return result


func reset(room_id: String) -> void:
	room = room_id
	layout = zones(room_id)
	data.clear()
	for zone in layout:
		data[zone.id] = {"remaining": cells(zone.template), "infected": true}


func _event(at: Vector2) -> Dictionary:
	return {"at": at, "edges": [], "changed": [], "removed": {}, "restored": [], "direct": []}


func pulse(at: Vector2) -> Dictionary:
	var event := _event(at)
	var affected_anchors := []
	for zone in layout:
		if at.distance_squared_to(Vector2(zone.center)) <= PULSE_RADIUS * PULSE_RADIUS:
			affected_anchors.append(zone.id)
			event.direct.append(zone.id)

	# The dependency list only names explicit visual links. Iterate outward from
	# all direct hits first so a multi-anchor pulse cannot report the same zone twice.
	var relations: Dictionary = DEPENDENCIES.get(room, {})
	var i := 0
	while i < affected_anchors.size():
		var parent: String = affected_anchors[i]
		for child: String in relations.get(parent, []):
			if not affected_anchors.has(child):
				affected_anchors.append(child)
				if data[child].infected:
					event.edges.append([parent, child])
		i += 1

	for zone in layout:
		var state: Dictionary = data[zone.id]
		var whole := affected_anchors.has(zone.id)
		var removed: Array[Vector2i] = []
		var remaining: Array[Vector2i] = []
		for offset: Vector2i in state.remaining:
			var center := Vector2(Vector2i(zone.center) + offset)
			if whole or at.distance_squared_to(center) <= PULSE_RADIUS * PULSE_RADIUS:
				removed.append(offset)
			else:
				remaining.append(offset)
		if not removed.is_empty() or (whole and state.infected):
			event.changed.append(zone.id)
		if not removed.is_empty():
			event.removed[zone.id] = removed
		state.remaining = remaining
		if whole:
			state.infected = false
	return event


func reinfect(targets: Array = SOURCE_TARGETS) -> Dictionary:
	# Only an authored preview cue can call this. No clock, probability, global
	# infection counter or conflicting same-tick ordering is implied.
	var origin := Vector2.ZERO
	for zone in layout:
		if zone.source:
			origin = Vector2(zone.center)
	var event := _event(origin)
	if room != "R3" or not data.S.infected:
		return event
	for zone in layout:
		if not (zone.id in SOURCE_TARGETS and zone.id in targets):
			continue
		var state: Dictionary = data[zone.id]
		if state.infected and state.remaining.size() == zone.template:
			continue
		state.remaining = cells(zone.template)
		state.infected = true
		event.changed.append(zone.id)
		event.restored.append(zone.id)
		event.edges.append(["S", zone.id])
	return event
