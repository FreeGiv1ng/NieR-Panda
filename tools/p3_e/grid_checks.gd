extends SceneTree

const World := preload("res://scripts/world/infection_world.gd")
const Config := preload("res://scripts/world/infection_config.gd")
const View := preload("res://scripts/world/infection_view.gd")
const Presets := preload("res://scenes/visual_tests/p2_e/infection/presets.gd")
const Layout := preload("res://scenes/visual_tests/p2_e/functions/layout.gd")
var checks := 0
var failures := 0


func check(label: String, ok: bool, observed = null) -> void:
	checks += 1
	failures += int(not ok)
	print(JSON.stringify({"assertion":label,"pass":ok,"observed":observed}))


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var grid := World.new()
	var counts := {}
	for n in Config.RADII:
		check("template_%d" % n, Config.template(n).size() == n and Config.template(n) == Presets.cells(n), n)
	for room in ["R1","R2","R3","R6","B"]:
		var count := 0
		var regions := 0
		var inherited := true
		for zone in Presets.zones(room):
			var id: String = room + "." + zone.id
			inherited = inherited and grid.zones[id].center == zone.center and grid.zones[id].kind == zone.kind
			inherited = inherited and grid.remaining(id) == Presets.cells(zone.template) and grid.infected(id)
			count += grid.remaining(id).size()
			regions += int(zone.template != 0)
		counts[room] = [regions,count]
		check("frozen_room_"+room,inherited,counts[room])
	check("13_zones_225_cells",counts == {"R1":[3,15],"R2":[2,50],"R3":[5,81],"R6":[1,21],"B":[2,58]},counts)
	check("function_catalog",Config.FUNCTIONS.size() == 16 and Config.SHOULD == Layout.SHOULD and Config.FUNCTIONS.has_all(Layout.CATALOG.keys()),Config.FUNCTIONS.keys())
	var e := grid.pulse("R1",Vector3(-4,0,2.751),0.5)
	check("edge_only_outside_center",e.changed.is_empty(),e)
	e = grid.pulse("R1",Vector3(-4,0,2.5),0.5)
	check("center_tangent_removes_one",grid.remaining("R1.A").size() == 4 and e.removed["R1.A"] == [Vector2i(0,1)] and e.visited.is_empty(),e)
	check("same_named_other_room_untouched",grid.remaining("R2.A").size()==29 and grid.progress("R1")==0.0,grid.function_state("R1.A"))
	e = grid.pulse("R1",Vector3(-4,0,1),0.0)
	check("center_implies_whole",grid.remaining("R1.A").is_empty() and grid.is_clean("R1","A"),e)
	check("repeat_side_effect_free",grid.pulse("R1",Vector3(-4,0,1),0.0).changed.is_empty())
	e = grid.pulse("R2",Vector3(0,0,0.5))
	check("multi_anchor",e.direct == ["R2.A","R2.B"] and e.removed["R2.A"].size()+e.removed["R2.B"].size()==50,e)
	var copy := grid.snapshot()
	copy.zones["R1.B"].remaining.clear()
	check("snapshot_does_not_alias",grid.remaining("R1.B").size()==5)
	check("bad_snapshot_refused_atomically",not grid.restore(copy) and grid.remaining("R1.B").size()==5)
	var graph := {"R3.S":["R3.A","R3.B"],"R3.A":["R3.C"],"R3.B":["R3.C"]}
	grid.configure(Config.REGIONS,graph)
	e = grid.pulse("R3",Vector3(-7,0,-5),0)
	check("single_parent_sufficient",grid.is_clean("R3","C") and grid.infected("R3.B"),e)
	# Source is active. Produce the same partial/clean mixture as a real preceding pulse.
	grid.pulse("R3",Vector3(8,0,-5),0)
	var restored := grid.reinfect()
	check("whole_templates_restored",restored.restored == {"R3.A":21,"R3.B":1,"R3.C":13}
		and grid.remaining("R3.A")==Presets.cells(21) and grid.remaining("R3.B")==Presets.cells(21)
		and grid.remaining("R3.C")==Presets.cells(13) and grid.infected("R3.C"),restored)
	e = grid.pulse("R3",Vector3(0,0,-5),0)
	check("diamond_each_node_once",e.visited==["R3.S","R3.A","R3.B","R3.C"],e)
	check("source_cleansed_stops_spread",not grid.source_active("R3") and grid.reinfect().changed.is_empty())
	var invalid := Config.REGIONS.duplicate(true)
	invalid.append(invalid[0])
	var old := grid.snapshot()
	check("duplicate_refused",not grid.configure(invalid,graph) and old==grid.snapshot(),grid.configuration_error)
	check("cycle_refused",not grid.configure(Config.REGIONS,{"R1.A":["R1.B"],"R1.B":["R1.A"]}),grid.configuration_error)
	check("unknown_refused",not grid.configure(Config.REGIONS,{"R1.B":["R1.X"]}),grid.configuration_error)
	check("unknown_parent_refused",not grid.configure(Config.REGIONS,{"R1.X":["R1.B"]}),grid.configuration_error)
	check("boss_root_cannot_be_indirect_pulse_target",not grid.configure(Config.REGIONS,{"B.A":["B.ROOT"]}),grid.configuration_error)
	grid.configure(Config.REGIONS,Config.CHILDREN)
	grid.pulse("R3",Vector3(6,0,3),0)
	grid.pulse("R3",Vector3(-6,0,3),0)
	grid.pulse("R3",Vector3(-7,0,-5),0)
	check("local_route_reaches_80",grid.progress("R3")==0.8)
	grid.reinfect()
	check("score_can_regress_static_not_reinfected",grid.progress("R3")==0.4 and grid.infected("R3.C"))
	grid.pulse("R3",Vector3(0,0,-5),0)
	check("source_clears_current_descendants",grid.progress("R3")==1.0 and not grid.source_active("R3"))
	# A legal in-room point just behind R1's north wall. LINK-02 uses its own Z=-11 frame.
	e = grid.pulse("R1",Vector3(-3,0,-7.5))
	check("cross_closed_wall_to_unloaded_repair",grid.function_state("H-01")=="conditional" and not grid.infected("LINK-02.H-01")
		and grid.infected("LINK-04.H-03") and grid.infected("LINK-03.H-02"),e)
	var rebuilt := World.new()
	var packed_snapshot := var_to_bytes(grid.snapshot())
	check("typed_snapshot_roundtrip",rebuilt.restore(bytes_to_var(packed_snapshot)) and rebuilt.snapshot()==grid.snapshot(),packed_snapshot.size())
	var view := View.new()
	root.add_child(view)
	view.setup(rebuilt,"LINK-02")
	check("unloaded_h_model_instantiated_from_state",view.functions["H-01"].state=="conditional" and view.functions["H-01"].position==Vector3(-3,0,0))
	rebuilt.set_terminal("R1","success")
	view.sync(1)
	check("previous_success_independent",view.functions["H-01"].state=="ready" and rebuilt.snapshot().spent.is_empty())
	view.setup(rebuilt,"R2")
	view.setup(rebuilt,"LINK-02")
	check("reenter_keeps_state",view.functions["H-01"].state=="ready")
	# An isolated goal in R2's entry threshold illustrates a partial cross-room cell hit,
	# from a pulse expressed in the adjacent LINK frame. The original rooms are 22 units apart.
	var rows := Config.REGIONS.duplicate(true)
	rows.append(["R2.Entry",Vector2i(0,7),5,World.INERTIA])
	rebuilt.configure(rows, Config.CHILDREN)
	e = rebuilt.pulse("LINK-02", Vector3(0,0,0),3.0)
	check("distinct_frame_partial_cross_room",rebuilt.infected("R2.Entry") and rebuilt.remaining("R2.Entry").size()==4 and
		e.removed["R2.Entry"]==[Vector2i(0,1)],e)
	view.setup(rebuilt,"R2")
	check("partial_view_matches_authority",view.regions["R2.Entry"].current_cells == rebuilt.remaining("R2.Entry"))
	rebuilt.configure(Config.REGIONS, Config.CHILDREN)
	rebuilt.pulse("B",Vector3(0,0,-2))
	check("ordinary_pulse_cannot_release_root",rebuilt.infected("B.ROOT"))
	rebuilt.pulse("REST",Vector3(-2,0,0),0)
	check("F_unlock_separate_no_claim",rebuilt.function_state("Capacity")=="ready" and rebuilt.snapshot().spent.is_empty())
	rebuilt.pulse("R1",Vector3(-3,0,-7.5))
	rebuilt.set_terminal("R1","success")
	var spent := rebuilt.snapshot()
	spent.spent = {"Capacity":true,"H-01":true}
	spent.checkpoints = {"CP-02":"skipped","CP-01":"active"}
	spent.story_complete = true
	check("restore_external_flags",rebuilt.restore(spent) and rebuilt.function_state("P-02")=="ready" and rebuilt.function_state("P-01")=="ready")
	check("R6_and_B_require_checkpoint_qualification",not rebuilt.access_ready("R6") and not rebuilt.access_ready("B"))
	spent.terminals["R5"] = "success"
	spent.checkpoints["CP-03"] = "skipped"
	spent.checkpoints["CP-BOSS"] = "active"
	check("R6_and_B_ready_after_required_actions",rebuilt.restore(spent) and rebuilt.access_ready("R6") and rebuilt.access_ready("B"))
	e = rebuilt.release_root_after_victory()
	check("global_traversal_unloaded",e.visited.size()==19 and rebuilt.progress("R1")==1.0 and rebuilt.progress("R3")==1.0
		and not rebuilt.infected("REST.F") and rebuilt.remaining("B.B").is_empty(),e.visited)
	check("root_and_repeat_keep_spent_flags",rebuilt.function_state("Capacity")=="spent" and rebuilt.function_state("H-01")=="spent"
		and rebuilt.release_root_after_victory().changed.is_empty(),rebuilt.snapshot().spent)
	# Import a reachable shared-subgraph state: parent was clean before a different source
	# repopulated its child. Pulse the already clean parent and traverse the child again.
	var fixture_edges := {"R3.D":["R3.C"]}
	rebuilt.configure(Config.REGIONS,fixture_edges)
	rebuilt.pulse("R3",Vector3(6,0,3),0)
	rebuilt.reinfect()
	e = rebuilt.pulse("R3",Vector3(6,0,3),0)
	check("already_clean_parent_reaches_reinfected_child",e.visited==["R3.D","R3.C"] and e.changed==["R3.C"],e)
	_test_floor(rebuilt)
	_test_views(rebuilt,view)
	_test_rebuild_cost(rebuilt,view)
	view.free()
	print(JSON.stringify({"assertions":checks,"failed":failures}))
	quit(int(failures!=0))


func _test_floor(g: World) -> void:
	g.configure(Config.REGIONS,Config.CHILDREN)
	check("flat_edge_inclusive",g.floor_at("R2",Vector3(-7.5,0,0))==World.DAMAGE)
	check("corner_inclusive_and_outside",g.floor_at("R2",Vector3(-7.5,0,-0.5))==World.DAMAGE and
		g.floor_at("R2",Vector3(-7.501,0,-0.5))==0)
	var hit := g.floor_intervals("R2",Vector3(-10,0,0),Vector3(10,0,0),World.DAMAGE)
	check("fast_transit_interval",hit==[Vector2(0.125,0.475)] and g.floor_at("R2",Vector3(10,0,0))==0,hit)
	var corner := g.cell_interval(Vector3(-8,0,0),Vector3(-7,0,-1),Vector2i(-7,0))
	check("corner_only_instant",corner==Vector2(0.5,0.5),corner)
	g.pulse("R2",Vector3(-7,0,0),0)
	check("single_cell_hazard_disappears",g.floor_at("R2",Vector3(-7,0,0))==0 and g.floor_at("R2",Vector3(-6,0,0))==World.DAMAGE)
	g.set_terminal("R2","success")
	check("success_removes_effect_not_tiles",g.floor_at("R2",Vector3(-6,0,0))==0 and g.remaining("R2.A").size()==28)
	var rows := Config.REGIONS.duplicate(true)
	rows.append(["R2.Blend",Vector2i(-4,0),5,World.INERTIA])
	rows.append(["R2.Duplicate",Vector2i(-4,0),5,World.DAMAGE])
	g.configure(rows,Config.CHILDREN)
	check("same_kind_union_both_types_compose",g.floor_at("R2",Vector3(-4,0,0))==(World.DAMAGE | World.INERTIA))


func _test_views(g: World, view: View) -> void:
	g.configure(Config.REGIONS,Config.CHILDREN)
	view.setup(g,"R2")
	check("visual_initial_damage_ink",view.regions["R2.A"].tiles.get_instance_shader_parameter("infection_kind")==1)
	g.set_terminal("R2","success")
	view.sync(1)
	check("terminal_neutral_ink_keeps_cells",view.regions["R2.A"].tiles.get_instance_shader_parameter("infection_kind")==0
		and view.regions["R2.B"].tiles.get_instance_shader_parameter("infection_kind")==0
		and view.regions["R2.A"].current_cells.size()==29)
	view.setup(g,"R5")
	view.sync(1,5,"",Vector3(-6,0,7),true)
	var supply = view.get_node("SupplyArea")
	check("four_supply_marks_true_center",supply.receiver.get_child_count()==4 and supply.receiver.visible and supply.receiver.position==Vector3(-6,0,7))
	view.sync(1.1,5,"",Vector3(-6,0,7),false)
	check("center_inside_without_grant_no_marks",not supply.receiver.visible)
	view.sync(1.2,0,"failure",Vector3.ZERO,false)
	check("guardian_segments_and_destruction",view.functions["R5"].integrity==0 and view.functions["R5"].state=="destroyed")
	g.set_terminal("R5","failure")
	view.sync(1.3,0,"failure",Vector3.ZERO,false)
	check("terminal_supply_field_removed",not supply.field.visible and not supply.receiver.visible)


func _test_rebuild_cost(g: World, view: View) -> void:
	g.configure(Config.REGIONS, Config.CHILDREN)
	view.setup(g,"R3")
	var mutate_us := []
	var sync_us := []
	for i in 120:
		var start := Time.get_ticks_usec()
		var e := g.pulse("R3",Vector3(-7,0,-5),4.5) if i % 2 == 0 else g.reinfect()
		mutate_us.append(Time.get_ticks_usec()-start)
		var changed_at := Time.get_ticks_usec()
		view.sync(i/60.0)
		sync_us.append(Time.get_ticks_usec()-changed_at)
		if i in [0,1]:
			check("region_mesh_matches_%d"%i,view.regions["R3.A"].current_cells==g.remaining("R3.A") and
				view.regions["R3.C"].current_cells==g.remaining("R3.C"),e)
	print(JSON.stringify({"fixture":"R3_120_alternating_grid_method_and_restore","engine":"headless",
		"mutation_us":mutate_us,"view_sync_us":sync_us}))
