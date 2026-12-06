extends SceneTree

const View := preload("res://scenes/visual_tests/p2_e/functions/inspection.tscn")
const Layout := preload("res://scenes/visual_tests/p2_e/functions/layout.gd")
const Model := preload("res://assets/functions/entity.gd")
var checks := []
var failures := []
var samples := {}
var viewer

func _initialize() -> void:
	run.call_deferred()

func check(label: String, ok: bool) -> void:
	checks.append({"check": label, "passed": ok})
	if not ok:
		failures.append(label)

func numbers(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func world_bounds(actor: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for m: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if m.mesh != null and m.is_visible_in_tree():
			var b := m.global_transform * m.get_aabb()
			result = b if first else result.merge(b)
			first = false
	return result

func test_catalog() -> void:
	var counts := {}
	for id: String in Layout.CATALOG:
		var kind: String = Layout.CATALOG[id][0]
		counts[kind] = counts.get(kind,0) + 1
		var obj := Model.new()
		obj.configure(kind,id == "CP-03")
		check(id + " builds a populated instance", obj.kind == kind and obj.body.get_child_count() > 1)
		obj.free()
	check("six roles / sixteen identities", counts == {"file":4,"crystal":1,"repair":3,"checkpoint":4,"guardian":1,"portal":3})
	check("fourteen Must / two adopted Should", Layout.CATALOG.size()-Layout.SHOULD.size() == 14 and Layout.SHOULD == ["F","Capacity"])
	check("P-01 gate external samples", not Layout.portal_available("P-01",{"story":true}) and
		not Layout.portal_available("P-01",{"CP-01":"active"}) and Layout.portal_available("P-01",{"story":true,"CP-01":"active"}))
	check("P-02 active or deliberately skipped", Layout.portal_available("P-02",{"CP-02":"active"}) and
		Layout.portal_available("P-02",{"CP-02":"skipped"}) and not Layout.portal_available("P-02",{"CP-02":"failed"}))
	check("P-03 only after R6 success", not Layout.portal_available("P-03",{}) and Layout.portal_available("P-03",{"R6":"success"}))
	samples["catalog_counts"] = counts

func test_hall(key: String) -> void:
	var hall = viewer.room
	var main: MeshInstance3D = hall.get_node("Floor/Main")
	var deck := main.global_transform * main.get_aabb()
	var z0 := -13.5 if key == "repair" else -12.5
	check(key+" actual main floor is three wide", is_equal_approx(deck.position.x,-1.5) and is_equal_approx(deck.end.x,1.5))
	check(key+" actual length includes thresholds", is_equal_approx(deck.position.z,z0) and is_equal_approx(deck.end.z,-8.5))
	var main_clear := true
	for piece: MeshInstance3D in hall.get_node("Walls").get_children():
		var b := piece.global_transform * piece.get_aabb()
		if b.position.x < 1.4999 and b.end.x > -1.4999 and b.end.z > z0+0.001 and b.position.z < -8.501:
			main_clear = false
	check(key+" walls outside main three-wide prism",main_clear)
	var id := "H-01" if key == "repair" else "CP-03"
	var extents := AABB()
	for i in viewer.events.cue_times.size():
		viewer.select_variant(i)
		viewer.sample_at(minf(viewer.clip_time+0.18,viewer.duration))
		var b := world_bounds(viewer.entities[id])
		extents = b if i == 0 else extents.merge(b)
	check(key+" working model geometry stays outside walking lane", extents.end.x <= -1.5)
	check(key+" function props add no colliders",hall.find_children("*","CollisionObject3D",true,false).is_empty())
	if key == "repair":
		var bay: MeshInstance3D = hall.get_node("Floor/Bay")
		var b := bay.global_transform * bay.get_aabb()
		check("3x3 left bay adjoins main lane", b.position.is_equal_approx(Vector3(-4.5,0,-12.5)) and b.end.is_equal_approx(Vector3(-1.5,0,-9.5)))
		check("H-01 center and reference proximity",viewer.entities[id].position == Vector3(-3,0,-11) and Layout.REPAIR_REACH == 1.1)
	else:
		check("CP-03 logical center and wall-mounted compact variant", viewer.logical_centers[id] == Vector2(0,-10)
			and viewer.entities[id].compact and is_equal_approx(viewer.entities[id].position.z,-10))
		check("discovery inlay reaches center",hall.has_node("Floor/InstrumentTrace") and hall.has_node("Floor/SnapshotTrace1"))
	samples[key+"_bounds"] = {"main_floor":[numbers(deck.position),numbers(deck.end)],
		"visible_entity_union":[numbers(extents.position),numbers(extents.end)],"model_root":numbers(viewer.entities[id].position),
		"functional_center":[viewer.logical_centers[id].x,viewer.logical_centers[id].y]}

func test_space(key: String) -> void:
	var old: Node = viewer.room
	viewer.select_exhibit(key)
	check(key+" releases previous room immediately",not is_instance_valid(old))
	var room = viewer.room
	var cameras := {"gallery":0,"r1":1,"rest":0,"r5":1,"transport":0,"occlusion":3}
	if cameras.has(key):
		var reference := Layout.Profiles.create(cameras[key])
		var camera: Camera3D = reference.get_node("Camera3D")
		check(key+" inherits archived camera and dimensions", room.camera.transform.is_equal_approx(camera.transform) and room.camera.fov == camera.fov
			and room.clear_columns == reference.clear_columns and room.clear_rows == reference.clear_rows)
		reference.free()
	if key != "occlusion":
		for i in viewer.events.cue_times.size():
			viewer.select_variant(i)
			check("%s cue %d externally reachable"%[key,i], viewer.variant == i and is_equal_approx(viewer.clip_time,viewer.events.cue_times[i]))
	if key in ["repair","checkpoint"]:
		test_hall(key)
	if key == "rest":
		check("rest four independent objects",viewer.entities.size()==4 and viewer.entities.F != viewer.entities.Capacity
			and viewer.entities.F.position == Vector3(-2,0,0) and viewer.entities.Capacity.position == Vector3(3,0,0)
			and viewer.entities["CP-02"].position == Vector3(0,0,-2) and viewer.entities["P-02"].position == Vector3(0,0,-4))
	if key == "core":
		check("13x11 / checkpoint and one-way landing", room.clear_columns==13 and room.clear_rows==11 and viewer.entities["CP-BOSS"].position==Vector3.ZERO
			and not viewer.entities.has("P-03") and Layout.ARRIVAL == Vector2(0,3))
	if key == "occlusion":
		check("rear / front / near wall samples under real occluders",viewer.occluder.position == Vector3(0,0,-2)
			and viewer.entities.size()==3 and room.get_node("Walls").visible)
	var scene_info := {}
	for id in viewer.entities:
		scene_info[id] = numbers(viewer.entities[id].position)
	samples[key] = {"entities":scene_info, "room_xz":[room.clear_columns,room.clear_rows],
		"camera_xyz":numbers(room.camera.position),"camera_fov":room.camera.fov}

func press(key: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = key
	viewer._input(e)

func test_input() -> void:
	viewer.focused = true
	press(KEY_3)
	press(KEY_RIGHT)
	check("number and right arrow select repair and its condition cue",viewer.exhibit=="repair" and viewer.variant==1 and not viewer.playing)
	press(KEY_SPACE)
	check("space resumes",viewer.playing)
	press(KEY_SPACE)
	check("space pauses",not viewer.playing)
	press(KEY_R)
	check("R replays from zero", viewer.playing and viewer.clip_time==0)
	press(KEY_ESCAPE)
	check("Escape resets and pauses",not viewer.playing and viewer.clip_time==0 and viewer.variant==0)
	press(KEY_F1)
	check("F1 hides instructions",not viewer.get_node("Controls").visible)
	press(KEY_F1)
	check("F1 restores instructions",viewer.get_node("Controls").visible)
	for i in 9:
		press(KEY_1+i)
		check("keyboard scene %d"%(i+1),viewer.exhibit==viewer.EXHIBITS[i])

func run() -> void:
	viewer = View.instantiate()
	root.add_child(viewer)
	await process_frame
	test_catalog()
	for key in viewer.EXHIBITS:
		test_space(key)
	test_input()
	viewer.free()
	await process_frame
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0],FileAccess.WRITE)
		if file == null:
			push_error("Cannot write requested layout evidence")
			quit(1)
			return
		file.store_string(JSON.stringify({"checks":checks,"failures":failures,"samples":samples},"  ")+"\n")
		file.close()
	print("E.4 layout: ", checks.size()," checks, failures: ", failures)
	quit(int(not failures.is_empty()))
