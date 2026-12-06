extends SceneTree

const VIEW := preload("res://scenes/visual_tests/p2_e/infection/inspection.tscn")
const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
var viewer
var checks: Array[Dictionary] = []
var failures: Array[String] = []
var trace := {}


func _initialize() -> void:
	run.call_deferred()


func check(label: String, condition: bool) -> void:
	checks.append({"check": label, "passed": condition})
	if not condition:
		failures.append(label)


func snapshot() -> Dictionary:
	var result := {}
	for id in viewer.regions:
		var zone = viewer.regions[id]
		result[id] = [zone.rendered_cells().size(), zone.anchor_infected]
	return result


func transient_count() -> int:
	var visible_count := 0
	for piece: MeshInstance3D in viewer.effects.find_children("*", "MeshInstance3D", true, false):
		if piece.is_visible_in_tree():
			visible_count += 1
	return visible_count


func test_room(exhibit: String, profile: int) -> void:
	viewer.select_exhibit(exhibit)
	var reference := Profiles.create(profile)
	var camera = reference.get_node("Camera3D")
	check(exhibit + " inherits exact E.1 camera transform and FOV",
		viewer.room.camera.transform.is_equal_approx(camera.transform) and viewer.room.camera.fov == camera.fov)
	check(exhibit + " room dimensions", viewer.room.clear_columns == Profiles.SIZES[profile].x
		and viewer.room.clear_rows == Profiles.SIZES[profile].y)
	reference.free()


func test_pulse() -> void:
	viewer.select_exhibit("boundary")
	var expected := [5, 4, 4, 0]
	for i in 4:
		viewer.select_variant(i)
		viewer.sample_at(0.799)
		check("before boundary case %d" % i, snapshot().A == [5, true] and transient_count() == 0)
		viewer.sample_at(0.80)
		var disk: MeshInstance3D = viewer.effects.disk
		var origin: Vector2 = viewer.latest.at
		check("immediate logical and rendered state %d" % i,
			snapshot().A == [expected[i], i != 3] and disk.is_visible_in_tree())
		check("full 4.5 radius on actual release XZ %d" % i,
			disk.mesh.size == Vector2(9,9) and Vector2(disk.position.x, disk.position.z) == origin)
		viewer.sample_at(0.99)
		check("fixed release and decreasing opacity %d" % i, Vector2(disk.position.x, disk.position.z) == origin
			and float(disk.material_override.get_shader_parameter("strength")) < 0.5)
		viewer.sample_at(1.10)
		check("release field clears %d" % i, transient_count() == 0)
	viewer.select_variant(4)
	viewer.sample_at(0.80)
	check("two anchor renderers clear together", snapshot() == {"A":[0,false],"B":[0,false]})


func test_network() -> void:
	viewer.select_exhibit("reinfection")
	var by_time := {}
	for t: float in [0.0,0.60,1.35,1.95,2.50,3.65,4.85]:
		viewer.sample_at(t)
		by_time[str(t)] = snapshot()
		match t:
			0.60:
				check("only A perimeter changes", snapshot().A[0] > 0 and snapshot().A[0] < 21
					and snapshot().A[1] and viewer.latest.changed == ["A"] and viewer.latest.edges.is_empty())
			1.35:
				check("A/C removed instantly", snapshot().A == [0,false] and snapshot().C == [0,false]
					and snapshot().B == [21,true])
			1.95:
				check("B receives a separate perimeter pulse", snapshot().B == [13,true]
					and viewer.latest.changed == ["B"] and viewer.latest.edges.is_empty())
			2.50:
				check("restore true template and anchor in same frame", snapshot().A == [21,true]
					and snapshot().B == [21,true] and snapshot().C == [13,true]
					and viewer.latest.restored == ["A","B","C"] and viewer.effects.injections[0].visible)
			3.65:
				check("S/A/B/C inactive; D/E survive", snapshot() == {"A":[0,false],"B":[0,false],"C":[0,false],
					"D":[21,true],"E":[5,true],"S":[0,false]})
			4.85:
				check("no source or visual propagation after source-off cue",
					viewer.latest.restored.is_empty() and transient_count() == 0)
	trace["reinfection"] = by_time
	viewer.select_exhibit("recursive")
	viewer.sample_at(1.25)
	var edges: Array = viewer.latest.edges
	var counts := []
	var max_offset := 0.0
	for i in edges.size():
		var pair: Array = edges[i]
		var start := Vector2(viewer.centers[pair[0]])
		var finish := Vector2(viewer.centers[pair[1]])
		var count := 0
		for piece: MeshInstance3D in viewer.effects.lanes[i].get_children():
			if piece.is_visible_in_tree():
				var point := Vector2(piece.global_position.x, piece.global_position.z)
				var nearest := Geometry2D.get_closest_point_to_segment(point, start, finish)
				max_offset = maxf(max_offset, nearest.distance_to(point))
				check("packet height on %s to %s at child %d" % [pair[0],pair[1],piece.get_index()],
					piece.global_position.y > 0 and piece.global_position.y < 0.1)
				count += 1
		counts.append(count)
	check("all three real links carry floor marks", edges == [["S","A"],["S","B"],["A","C"]]
		and not counts.has(0) and max_offset < 0.00001)
	trace["links_at_1_25_seconds"] = {"edges":edges,"visible_pieces":counts,"max_distance_from_segments":max_offset}
	viewer.sample_at(2.10)
	check("end of recursive clip clears links", transient_count() == 0)
	var nodes: int = viewer.find_children("*", "", true, false).size()
	for i in 16:
		viewer.sample_at(0.81)
		viewer.sample_at(1.25)
		viewer.sample_at(0.0)
	check("sixteen replays and cancels restore initial renderers and node count",
		nodes == viewer.find_children("*", "", true, false).size() and transient_count() == 0
		and snapshot().A == [21,true] and snapshot().S == [0,true])
	viewer.set_playing(false)
	viewer._process(0.25)
	check("pause holds sample time", viewer.clip_time == 0.0)
	viewer.set_playing(true)
	viewer._process(0.25)
	check("resume advances same clock", viewer.clip_time == 0.25)
	viewer.set_playing(false)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path():
		quit(1)
		return
	viewer = VIEW.instantiate()
	root.add_child(viewer)
	await process_frame
	viewer.set_playing(false)
	test_room("R2",1)
	check("R2 fifty rendered cells", snapshot() == {"A":[29,true],"B":[21,true]})
	test_room("R3",2)
	test_room("B",3)
	check("Boss room uses archived three-cell model", viewer.actors.get_child(0).scene_file_path == "res://assets/boss/panda_core.tscn"
		and viewer.actors.get_child(0).position == Vector3(0,0,-2))
	test_pulse()
	test_network()
	var before: WeakRef = weakref(viewer.room)
	viewer.select_exhibit("materials")
	check("changing exhibit frees old room", before.get_ref() == null)
	viewer.set_particles(false)
	check("region-wide chip toggle", not viewer.regions.Sample.fragments.is_visible_in_tree())
	viewer.set_entities(false)
	check("comparison actors toggle together", not viewer.actors.is_visible_in_tree())
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"trace":trace}, "  ") + "\n")
	file.close()
	viewer.free()
	await process_frame
	print("E3 inspection: ", checks.size(), " checks, failures ", failures)
	quit(int(not failures.is_empty()))
