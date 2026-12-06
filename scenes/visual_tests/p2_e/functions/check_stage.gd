extends SceneTree

const VIEW := preload("res://scenes/visual_tests/p2_e/functions/inspection.tscn")
const Layout := preload("res://scenes/visual_tests/p2_e/functions/layout.gd")
const Model := preload("res://assets/functions/entity.gd")
const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")

var viewer
var checks: Array[Dictionary] = []
var failures: Array[String] = []
var trace := {}


func _initialize() -> void:
	run.call_deferred()


func verify(label: String, ok: bool) -> void:
	checks.append({"check": label, "passed": ok})
	if not ok:
		failures.append(label)


func select(key: String) -> void:
	viewer.select_exhibit(key)
	viewer.set_playing(false)


func sample(t: float) -> void:
	viewer.sample_at(t)


func state(id: String) -> String:
	return viewer.entities[id].state


func visible_exit() -> int:
	var count := 0
	for part in viewer.events.exit_parts:
		count += int(part.is_visible_in_tree())
	return count


func check_catalog() -> void:
	var built := {}
	var tally := {}
	for id: String in Layout.CATALOG:
		var model := Model.new()
		viewer.room.add_child(model)
		var kind: String = Layout.CATALOG[id][0]
		model.configure(kind, id == "CP-03")
		tally[kind] = tally.get(kind, 0) + 1
		built[id] = {"category": model.kind, "placement": Layout.CATALOG[id][1], "compact": model.compact}
		verify("instantiate " + id, model.kind == kind and model.body.get_child_count() > 0 and model.compact == (id == "CP-03"))
		model.free()
	trace.catalog = built
	verify("16 identities, 14 Must and admitted file F + Capacity Should", built.size() == 16 and Layout.SHOULD == ["F","Capacity"])
	verify("six reusable model responsibilities", tally == {"file":4,"repair":3,"checkpoint":4,"crystal":1,"guardian":1,"portal":3})
	verify("P-01 requires both story and active CP-01", Layout.portal_available("P-01", {"story":true,"CP-01":"active"}) and not Layout.portal_available("P-01", {"story":true}) and not Layout.portal_available("P-01", {"CP-01":"active"}))
	verify("P-02 supports explicit skip and success, rejects failure", Layout.portal_available("P-02", {"CP-02":"skipped"}) and Layout.portal_available("P-02", {"CP-02":"active"}) and not Layout.portal_available("P-02", {"CP-02":"failed"}))
	verify("P-03 requires R6 success", Layout.portal_available("P-03", {"R6":"success"}) and not Layout.portal_available("P-03", {}))
	for pair in [["gallery",0],["r1",1],["rest",0],["r5",1],["transport",0],["occlusion",3]]:
		select(pair[0])
		var ref := Profiles.create(pair[1])
		var cam := ref.get_node("Camera3D") as Camera3D
		verify("fixed E.1 framing " + pair[0], viewer.room.camera.transform.is_equal_approx(cam.transform) and is_equal_approx(viewer.room.camera.fov,cam.fov) and viewer.room.clear_columns == ref.clear_columns and viewer.room.clear_rows == ref.clear_rows)
		ref.free()


func check_files() -> void:
	select("r1")
	var trace_rows := []
	for row in [[0.0, [5,5,5],["infected","infected","infected"]], [1.03,[4,5,5],["partial","infected","infected"]],
			[1.7,[0,5,5],["cleansed","infected","infected"]], [2.1,[0,5,5],["restored","infected","infected"]],
			[2.70,[0,0,0],["restored","cleansed","cleansed"]], [3.4,[0,0,0],["restored","restored","restored"]]]:
		sample(row[0])
		var cells := []
		var states := []
		for id in ["A","B","C"]:
			var region = viewer.events.zones[id]
			cells.append(region.rendered_cells().size())
			states.append(state("R1." + id))
		verify("R1 real tiles and persistent files at %.2f" % row[0], cells == row[1] and states == row[2] and viewer.entities.size()==3)
		trace_rows.append({"seconds": row[0], "submitted_cells": cells, "models": states})
	sample(2.72)
	verify("only the real B to C link carries the recursive flow", viewer.events.pulse_record.edges == [["B","C"]] and viewer.events.marks.lanes[0].is_visible_in_tree() and not viewer.events.marks.lanes[1].is_visible_in_tree())
	sample(0)
	verify("rewind restores E.3 state and clears the pulse", viewer.events.zones.A.rendered_cells().size()==5 and not viewer.events.marks.disk.visible)
	trace.r1 = trace_rows


func check_halls() -> void:
	select("repair")
	var room = viewer.room
	var main = room.get_node("Floor/Main")
	var side = room.get_node("Floor/Bay")
	verify("actual LINK-02 floor is three wide by five long", main.mesh.size == Vector2(3,5) and room.clear_columns == 3)
	verify("actual 3x3 side bay touches west side of main strip", side.mesh.size == Vector2(3,3) and side.position == Vector3(-3,0,-11) and side.position.x + side.mesh.size.x/2 == -1.5)
	verify("repair center and reference reach", viewer.entities["H-01"].position == Vector3(-3,0,-11) and is_equal_approx(Layout.REPAIR_REACH, 1.1))
	verify("bay and repair have no movement blocker", room.find_children("*","CollisionObject3D",true,false).is_empty())
	for i in 6:
		viewer.select_variant(i)
		var expected: String = ["infected","conditional","ready","full","success","spent"][i]
		var unit = viewer.entities["H-01"]
		verify("repair " + expected, state("H-01") == expected and unit.feedback.visible == (i == 4) and viewer.events.zones["H-01"].anchor_infected == (i==0))
		if i in [3,4]:
			verify("near repair while " + expected, viewer.cleaner.position.distance_to(unit.position) <= Layout.REPAIR_REACH)
	select("checkpoint")
	var cp = viewer.entities["CP-03"]
	verify("LINK-05 has 3x4 through floor, no collision object", viewer.room.get_node("Floor/Main").mesh.size == Vector2(3,4) and viewer.room.find_children("*","CollisionObject3D",true,false).is_empty())
	verify("CP-03 compact with logical center (0,-10)", cp.compact and viewer.logical_centers["CP-03"] == Vector2(0,-10))
	var max_x := -INF
	for piece: MeshInstance3D in cp.find_children("*", "MeshInstance3D", true, false):
		var bounds := piece.global_transform * piece.get_aabb()
		max_x = maxf(max_x,bounds.end.x)
	verify("compact mesh stays west of the entire three-unit passage", max_x <= -1.5)
	trace.halls = {"repair_floor": [3,5], "repair_annex":[3,3], "repair_reach":Layout.REPAIR_REACH,
			"cp03_floor":[3,4],"cp03_west_wall_inner_x":-1.5,"cp03_mesh_max_x":max_x}
	for i in 6:
		viewer.select_variant(i)
		sample(viewer.clip_time + .24)
		var expected: String = ["ready","skipped","ready","failed","success","active"][i]
		verify("CP-03 example %d %s" % [i,expected], cp.state == expected and cp.feedback.visible == (i==4) and cp.badges.Rejected.visible == (i==3) and cp.badges.Bypass.visible == (i==1))


func check_rest() -> void:
	select("rest")
	var expected := {"F":Vector3(-2,0,0),"Capacity":Vector3(3,0,0),"CP-02":Vector3(0,0,-2),"P-02":Vector3(0,0,-4)}
	for id: String in expected:
		verify("rest position "+id, viewer.entities[id].position == expected[id])
	verify("file and crystal are separate rendered entities", viewer.entities.F != viewer.entities.Capacity and viewer.entities.F.kind == "file" and viewer.entities.Capacity.kind == "crystal")
	for i in 7:
		viewer.select_variant(i)
		var expected_crystal: String = ["locked","unlocked","ready","success","spent","spent","spent"][i]
		verify("file, crystal and portal cue %d" % i, state("F")==("infected" if i==0 else "restored") and state("Capacity")==expected_crystal and state("P-02")==("locked" if i<5 else "ready") and visible_exit()==(3 if i<5 else 0))
	select("core")
	verify("CORE ACCESS 13x11, established arrival and CP", viewer.room.clear_columns==13 and viewer.room.clear_rows==11 and viewer.cleaner.position==Vector3(0,0,3) and viewer.entities["CP-BOSS"].position==Vector3.ZERO)
	for i in 3:
		viewer.select_variant(i)
		verify("CP-BOSS success opens only the combat exit %d" % i, state("CP-BOSS")==["ready","success","active"][i] and visible_exit()==(3 if i==0 else 0) and viewer.room.get_node("Gates/Cell_0_6").is_visible_in_tree())


func check_r5() -> void:
	select("r5")
	var power = viewer.events.supply
	var fill = power.field.get_node("Fill")
	var bounds: AABB = fill.global_transform * fill.get_aabb()
	verify("continuous fill covers x[-6,6] z[1,7]", is_equal_approx(bounds.position.x,-6) and is_equal_approx(bounds.end.x,6) and is_equal_approx(bounds.position.z,1) and is_equal_approx(bounds.end.z,7))
	trace.r5 = []
	for i in 12:
		viewer.select_variant(i)
		var unit = viewer.entities.R5
		var active_segments := 0
		for segment: MeshInstance3D in unit.segments:
			active_segments += int(segment.material_override in [unit.palette.live, unit.palette.amber])
		var expected_level: int = [6,6,6,6,5,4,3,2,1,0,3,3][i]
		verify("R5 actual lit segments and local receiver %d" % i, active_segments==expected_level and unit.integrity==expected_level and power.field.visible==(i not in [0,9,11]) and power.receiver.visible==(i not in [0,1,9,11]))
		trace.r5.append({"cue":i,"lit":active_segments,"state":unit.state,"field":power.field.visible,"receiver":power.receiver.visible, "player_xz":[viewer.cleaner.position.x,viewer.cleaner.position.z]})
	for pair in [[Vector3(-6,0,1),true],[Vector3(6,0,7),true],[Vector3(0,0,4),true],[Vector3(6.0001,0,7),false],[Vector3(0,0,0.9999),false]]:
		power.set_supply(true, pair[0], 1.8)
		verify("inclusive supply centre "+str(pair[0]), power.receiving==pair[1])
	sample(3.56)
	verify("node destruction leaves CLEANER intact", viewer.entities.R5.state=="destroyed" and viewer.cleaner.is_visible_in_tree() and not power.active and not power.receiving)
	sample(5.18)
	verify("successful example retains 3 segments and withdraws supply", viewer.entities.R5.state=="stable" and viewer.entities.R5.integrity==3 and not power.active and not power.receiving)


func check_transport() -> void:
	select("transport")
	var fx = viewer.events
	var counts := []
	for row in [[0.2,"locked",0], [.9,"ready",0], [1.55,"transit",1], [2.18,"transit",2], [2.84,"transit",3], [3.64,"arrived",0]]:
		sample(row[0])
		var drawn := []
		for id in ["extract","transfer","reconstruct"]:
			drawn.append(fx.clouds[id].multimesh.visible_instance_count)
		verify("P2-D timed batch at %.2f" % row[0], state("P-03")==row[1] and (int(drawn[0]>0)+int(drawn[1]>0)+int(drawn[2]>0)) == (0 if row[2]==0 else 1) and (row[2]==0 or drawn[row[2]-1]>0))
		verify("CLEANER position and grid removal at %.2f" % row[0], viewer.cleaner.position.x==(-3 if row[2] in [1,2] or row[0]<1.20 else 3) and ((fx.mask.progress>0 and fx.mask.progress<1) if row[2] in [1,3] else is_equal_approx(fx.mask.progress,1 if row[2]==2 else 0)))
		counts.append({"seconds":row[0],"extract_transfer_reconstruct":drawn,"cleaner_removed":fx.mask.progress,"player_xz":[viewer.cleaner.position.x, viewer.cleaner.position.z]})
	trace.transport = counts
	var start_nodes: int = viewer.find_children("*","Node",true,false).size()
	var stable := true
	for i in 24:
		sample(1.56 if i%2==0 else 2.82)
		sample(0.0)
		for id in fx.clouds:
			stable = stable and fx.clouds[id].multimesh.visible_instance_count==0
		stable = stable and fx.mask.progress==0 and state("P-03")=="locked" and viewer.cleaner.position.x==-3
	verify("24 cancel/replay cycles retain node count and restore materials", stable and viewer.find_children("*","Node",true,false).size()==start_nodes)
	for i in fx.mask.parts.size():
		stable = stable and fx.mask.parts[i].material_override==fx.mask.originals[i]
	verify("restored all original CLEANER mesh overrides",stable and fx.mask.parts.size()>0)
	viewer.set_playing(false)
	viewer._process(.22)
	verify("pause holds frame", viewer.clip_time==0)
	viewer.set_playing(true)
	viewer._process(.22)
	verify("resume advances clock", is_equal_approx(viewer.clip_time,.22))
	var old: WeakRef = weakref(fx)
	select("core")
	verify("changing exhibit releases all previous effects", old.get_ref()==null)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path():
		push_error("Expected -- <absolute report path>")
		quit(1)
		return
	viewer = VIEW.instantiate()
	root.add_child(viewer)
	await process_frame
	check_catalog()
	check_files()
	check_halls()
	check_rest()
	check_r5()
	check_transport()
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	if not f:
		push_error("Cannot write E.4 state report")
		quit(1)
		return
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"trace":trace},"  ")+"\n")
	f.close()
	viewer.free()
	await process_frame
	print("E4 stage checks: ", checks.size(), "; failures: ", failures)
	quit(int(not failures.is_empty()))
