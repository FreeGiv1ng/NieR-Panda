extends SceneTree

const Presets := preload("res://scenes/visual_tests/p2_e/infection/presets.gd")
const REGION_PATH := "res://assets/infection/region.gd"
# Independent footprints, read north to south. Each row is centred at x=0.
const ROW_WIDTHS := {5: [1, 3, 1], 13: [1, 3, 5, 3, 1], 21: [3, 5, 5, 5, 3],
	29: [1, 5, 5, 7, 5, 5, 1], 37: [3, 5, 7, 7, 7, 5, 3]}
const EXPECTED_ROOMS := {"R1": [3, 15], "R2": [2, 50], "R3": [5, 81],
	"R6": [1, 21], "B": [2, 58]}
const FLOOR_SIZE := {"R1": Vector2i(21, 17), "R2": Vector2i(21, 17), "R3": Vector2i(25, 21),
	"R6": Vector2i(25, 21), "B": Vector2i(29, 25)}

var failures: Array[String] = []
var checks := 0
var cases: Array[Dictionary] = []
var state := Presets.new()
var region_script: Script


func _initialize() -> void:
	run.call_deferred()


func check(label: String, condition: bool) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)


func footprint(count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var widths: Array = ROW_WIDTHS[count]
	for row in widths.size():
		var width: int = widths[row]
		for column in width:
			result.append(Vector2i(column - (width >> 1), row - (widths.size() >> 1)))
	return result


func same_members(actual: Array, expected: Array) -> bool:
	if actual.size() != expected.size():
		return false
	for item in expected:
		if actual.count(item) != 1:
			return false
	return true


func coordinates(points: Array) -> Array:
	var pairs := []
	for p: Vector2i in points:
		pairs.append([p.x, p.y])
	return pairs


func has_unit_tiles(mesh: ArrayMesh, cells: Array) -> bool:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var triangles: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if points.size() != 4 * cells.size() or triangles.size() != 6 * cells.size():
		return false
	var sheet_y := points[0].y
	for i in cells.size():
		var xz := Vector2(cells[i])
		var corners := []
		for j in 4:
			var p := points[i * 4 + j]
			if not is_equal_approx(p.y, sheet_y):
				return false
			corners.append(Vector2(p.x, p.z) - xz)
		if not same_members(corners, [Vector2(-0.5,-0.5), Vector2(0.5,-0.5), Vector2(0.5,0.5), Vector2(-0.5,0.5)]):
			return false
	return true


func rendered_zone(kind: int, points: Array, center: Vector2i):
	var region = region_script.new()
	root.add_child(region)
	region.position = Vector3(center.x, 0, center.y)
	region.configure(kind, points, false)
	region.sample(0.8)
	return region


func geometry() -> Dictionary:
	var templates := []
	for count: int in ROW_WIDTHS:
		var cells := Presets.cells(count)
		var reference := footprint(count)
		check("I-%02d row footprint and centred origin" % count, same_members(cells, reference)
			and cells.has(Vector2i.ZERO))
		if region_script != null:
			var region = rendered_zone(0, cells, Vector2i.ZERO)
			check("I-%02d visible transforms" % count, same_members(region.rendered_cells(), reference))
			region.free()
		templates.append({"count": count, "r": Presets.RADII[count], "row_widths": ROW_WIDTHS[count],
			"members_xz": coordinates(cells)})
	var total_zones := 0
	var total_cells := 0
	var rooms := {}
	for key: String in EXPECTED_ROOMS:
		var occupied := {}
		var records := []
		for zone in Presets.zones(key):
			if zone.source:
				check("source does not add ground", key == "R3" and zone.id == "S"
					and zone.center == Vector2i(0, -5) and Presets.cells(zone.template).is_empty())
				continue
			var reference := footprint(zone.template)
			var cells := Presets.cells(zone.template)
			var in_room := true
			for local in cells:
				var p: Vector2i = zone.center + local
				var size: Vector2i = FLOOR_SIZE[key]
				in_room = in_room and absi(p.x) <= (size.x >> 1) and absi(p.y) <= (size.y >> 1)
				occupied[p] = true
			check("%s.%s within room" % [key, zone.id], in_room)
			if region_script != null:
				var region = rendered_zone(zone.kind, cells, zone.center)
				check("%s.%s floor instances" % [key, zone.id], same_members(region.rendered_cells(), reference))
				region.free()
			records.append({"id": zone.id, "center_xz": [zone.center.x, zone.center.y],
				"template": zone.template, "kind": ["normal", "damage", "inertia"][zone.kind]})
		check("%s distinct occupied cells and zones" % key,
			[records.size(), occupied.size()] == EXPECTED_ROOMS[key])
		rooms[key] = {"zones": records, "unique_cells": occupied.size()}
		total_cells += occupied.size()
		total_zones += records.size()
	check("13 initial areas, 225 full cells", total_zones == 13 and total_cells == 225)
	return {"templates": templates, "rooms": rooms, "areas": total_zones, "cells": total_cells,
		"actual_submitted_mesh_centers_checked": region_script != null}


func region_visuals() -> void:
	var presets := footprint(37)
	for kind in 3:
		var region = rendered_zone(kind, presets, Vector2i(-4, 2))
		var tiles: MeshInstance3D = region.get_node("InfectedTiles")
		var fragments: MultiMeshInstance3D = region.get_node("PollutionFragments")
		var center: MeshInstance3D = region.get_node("Anchor/Center")
		var material := center.material_override
		var batch := fragments.multimesh
		check("floor pattern parameter %d" % kind, tiles.get_instance_shader_parameter("infection_kind") == kind)
		check("reference tile vertices bound complete cells %d" % kind,
			has_unit_tiles(tiles.mesh, presets))
		check("centre aligned to logical anchor %d" % kind, center.global_position.x == -4
			and center.global_position.z == 2 and not region.get_node("Anchor/SourceOuterRim").visible)
		check("regional chip budget and shared geometry %d" % kind, batch.instance_count == 8
			and batch.visible_instance_count == 8 and batch.mesh.resource_path == "res://assets/effects/p2_d/chip.tres")
		region.set_state([], false)
		check("immediate tile withdrawal and spent anchor %d" % kind, region.rendered_cells().is_empty()
			and center.material_override != material)
		region.sample(1.0)
		check("expired chip batch %d" % kind, batch.visible_instance_count == 0)
		region.reset_visuals()
		region.sample(0.15, false)
		check("particle switch %d" % kind, batch.visible_instance_count == 0 and not fragments.visible)
		region.sample(0.15)
		check("replay and clean visual-only geometry %d" % kind, batch.visible_instance_count == 8
			and same_members(region.rendered_cells(), presets)
			and region.find_children("*", "CollisionObject3D", true, false).is_empty())
		region.free()
	var source = region_script.new()
	root.add_child(source)
	source.configure(0, [], true)
	var wave: MeshInstance3D = source.get_node("Anchor/SourcePulse")
	source.sample(0.2)
	var first := wave.scale.x
	source.sample(0.9)
	check("double source rim and outward wave", wave.visible and wave.scale.x > first
		and source.get_node("Anchor/SourceOuterRim").visible and source.rendered_cells().is_empty())
	source.set_state([], false)
	check("source-off hides active feedback immediately", not wave.visible)
	source.free()


func boundary() -> void:
	for sample: Array in [["edge only", 6.0, 5], ["peripheral centre", 5.3, 4],
			["exact circumference", 5.5, 4], ["just outside centre", 5.5001, 5], ["anchor", 0.0, 0]]:
		state.reset("TEST")
		var event := state.pulse(Vector2(sample[1], 0))
		var remaining: Array = state.data.A.remaining
		var expected := footprint(5)
		if sample[2] == 4:
			expected.erase(Vector2i.RIGHT)
		elif sample[2] == 0:
			expected.clear()
		check(sample[0], same_members(remaining, expected) and state.data.A.infected == (sample[2] > 0)
			and event.edges.is_empty())
		if region_script != null:
			var region = rendered_zone(0, footprint(5), Vector2i.ZERO)
			region.set_state(remaining, state.data.A.infected)
			check(sample[0] + " immediate mesh update", same_members(region.rendered_cells(), expected))
			region.free()
		cases.append({"case": sample[0], "release_xz": [sample[1], 0], "remaining": coordinates(remaining),
			"infected_anchor": state.data.A.infected})
	state.reset("R2")
	var both := state.pulse(Vector2(0, 0.5))
	check("one pulse covers two independent anchors",
		same_members(both.direct, ["A", "B"]) and both.edges.is_empty()
		and state.data.A.remaining.is_empty() and state.data.B.remaining.is_empty())
	cases.append({"case": "R2 midpoint", "release_xz": [0, 0.5], "direct": both.direct, "removed_cells": 50})


func clean_areas() -> Array:
	var ids := []
	for id in ["A", "B", "C", "D", "E"]:
		if not state.data[id].infected and state.data[id].remaining.is_empty():
			ids.append(id)
	return ids


func record_state(label: String, event: Dictionary) -> void:
	var counts := {}
	var anchors := {}
	for id in state.data:
		counts[id] = state.data[id].remaining.size()
		anchors[id] = state.data[id].infected
	cases.append({"case": label, "remaining_counts": counts, "infected_anchors": anchors,
		"complete_A_to_E": clean_areas(), "edges": event.edges.duplicate(true),
		"changed": event.changed.duplicate(), "direct": event.direct.duplicate()})


func network() -> void:
	state.reset("R1")
	var file := state.pulse(Vector2(5, -3))
	check("R1 B clears C along its single configured edge", file.edges == [["B", "C"]]
		and state.data.A.infected and same_members(file.changed, ["B", "C"]))
	state.reset("R3")
	var rim := state.pulse(Vector2(-7, -10.8))
	check("peripheral cells alone", rim.direct.is_empty() and rim.edges.is_empty()
		and same_members(rim.changed, ["A"]) and clean_areas().is_empty()
		and state.data.A.remaining.size() < 21 and state.data.A.infected)
	record_state("R3 peripheral only", rim)
	var inject := state.reinfect(["A"])
	check("partial template restored from source", inject.edges == [["S", "A"]]
		and same_members(state.data.A.remaining, footprint(21)) and state.data.A.infected)
	record_state("restore partial template", inject)
	var direct_a := state.pulse(Vector2(-7, -5))
	check("direct A recursively clears C", direct_a.direct == ["A"] and direct_a.edges == [["A", "C"]]
		and same_members(clean_areas(), ["A", "C"]) and state.data.B.remaining.size() == 21)
	record_state("direct A", direct_a)
	var reactivate_c := state.reinfect(["C"])
	check("S reaches C directly while A stays clean", reactivate_c.edges == [["S", "C"]]
		and clean_areas() == ["A"] and same_members(state.data.C.remaining, footprint(13)))
	record_state("direct source-to-C injection", reactivate_c)
	state.reset("R3")
	state.pulse(Vector2(-7, -5))
	state.pulse(Vector2(7, -5))
	state.pulse(Vector2(6, 3))
	state.pulse(Vector2(-6, 3))
	check("all five areas can be complete independently of S", clean_areas().size() == 5 and state.data.S.infected)
	inject = state.reinfect(["D", "A", "C", "B", "E", "C"])
	check("source restores only three originally assigned templates and anchors",
		same_members(inject.edges, [["S", "A"], ["S", "B"], ["S", "C"]])
		and same_members(clean_areas(), ["D", "E"])
		and same_members(state.data.A.remaining, footprint(21))
		and same_members(state.data.B.remaining, footprint(21))
		and same_members(state.data.C.remaining, footprint(13)))
	record_state("source restores A/B/C only", inject)
	state.reset("R3")
	var root_cleared := state.pulse(Vector2(0, -5))
	check("source recursive event", same_members(root_cleared.changed, ["S", "A", "B", "C"])
		and root_cleared.direct == ["S"] and not state.data.S.infected
		and same_members(root_cleared.edges, [["S", "A"], ["S", "B"], ["A", "C"]])
		and same_members(state.data.D.remaining, footprint(21)) and same_members(state.data.E.remaining, footprint(5)))
	record_state("source clear, independent D and E", root_cleared)
	var stopped := state.reinfect()
	check("source-off cue produces no propagation or restoration", stopped.changed.is_empty()
		and stopped.edges.is_empty() and same_members(clean_areas(), ["A", "B", "C"]))
	record_state("injection cue after source disabled", stopped)
	state.pulse(Vector2(6, 3))
	check("four complete zones; S excluded", same_members(clean_areas(), ["A", "B", "C", "D"]))
	var again := state.pulse(Vector2(0, -5))
	check("repeated source pulse has no duplicate recovery", again.changed.is_empty() and again.edges.is_empty())
	state.reset("R3")
	check("reset restores five zones, no extra source cells", clean_areas().is_empty()
		and state.data.S.infected and state.data.S.remaining.is_empty())


func save_json(path: String, record: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check("open output " + path, false)
		return
	file.store_string(JSON.stringify(record, "  ") + "\n")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Supply -- <existing absolute evidence directory>.")
		quit(2)
		return
	if DisplayServer.get_name() != "headless":
		region_script = load(REGION_PATH)
		check("region mesh reader loaded", region_script != null)
	var geometry_report := geometry()
	geometry_report["failures"] = failures.duplicate()
	geometry_report["checks"] = checks
	geometry_report["engine"] = Engine.get_version_info().string
	geometry_report["display"] = DisplayServer.get_name()
	save_json(args[0].path_join("geometry.json"), geometry_report)
	var geometry_checks := checks
	if region_script != null:
		region_visuals()
	boundary()
	network()
	save_json(args[0].path_join("state.json"), {"cases": cases, "pulse_reference_radius": Presets.PULSE_RADIUS,
		"state_checks": checks - geometry_checks, "total_checks_including_geometry": checks, "failures": failures,
		"scope": "Independent full-cell row footprints and local preview events. No gameplay or collision simulation."})
	print("P2-E.3 geometry and state: ", checks, " checks; failures: ", failures.size())
	quit(1 if not failures.is_empty() else 0)
