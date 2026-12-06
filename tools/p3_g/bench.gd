extends SceneTree

const MAIN := preload("res://main.tscn")
const RoomSpec := preload("res://scripts/world/room_spec.gd")
const LoadFixture := preload("res://tools/p3_g/bench_load.gd")
const WARMUP := 120
const SAMPLE := 540
var controller: Node
var fixture: LoadFixture
var tier := 0
var cap := 0
var tick := 0
var direction := -1
var last_pulse := -180
var folder: String
var ticks: Array = []
var frames := PackedInt64Array()
var stages: Array = []
var process_us := 0
var pre_draw_us := 0
var split_frames := false
var events: Array = []
var ledger: Array = []
var releases: Array = []
var errors: Array[String] = []
var headless := false


func _initialize() -> void:
	run.call_deferred()


func create_session() -> void:
	controller = MAIN.instantiate()
	var spec := RoomSpec.new()
	spec.card = "R3"
	controller.initial_room = spec
	root.add_child(controller)
	var s = controller.session
	var player = s.room.get_node("Cleaner")
	player.position = Vector3(6.2,0,2)
	player.set_replay_enabled(true)
	fixture = LoadFixture.new()
	fixture.configure(s,tier)
	s.combat.measure_parts = true


func draw_stamp() -> void:
	if tick >= WARMUP and tick < WARMUP + SAMPLE:
		frames.append(Time.get_ticks_usec())
		if split_frames:
			stages.append([process_us,pre_draw_us,controller.session.physics_step,controller.session.combat.last_step_usec])


func process_stamp() -> void:
	process_us = Time.get_ticks_usec()


func pre_stamp() -> void:
	pre_draw_us = Time.get_ticks_usec()


func event(e: Dictionary) -> void:
	if tick >= WARMUP and tick < WARMUP + SAMPLE:
		events.append(e.duplicate(true))


func resource_row(row: Dictionary) -> void:
	if tick >= WARMUP and tick < WARMUP + SAMPLE:
		ledger.append(row.duplicate())


func feed() -> void:
	var s = controller.session
	var p = s.room.get_node("Cleaner")
	# Previous settled step, before refilling the fleet or rotating the fixtures.
	if tick >= WARMUP and tick < WARMUP + SAMPLE:
		ticks.append([tick,s.physics_step,s.logic_seconds,p.position.x,p.position.z,
			p.velocity.length(),s.combat.hp,s.resources.energy,s.combat.shots.size(),
			s.grid.revision,s.grid.progress("R3"),s.grid.remaining("R3.B").size(),
			s.combat.last_checks,s.combat.last_graze_queries,s.combat.last_parts_queries,
			s.combat.last_parts_usec,s.combat.last_step_usec,s.last_view_usec])
	fixture.step()
	if p.position.z < -2.55:
		direction = 1
	elif p.position.z > 2.55:
		direction = -1
	var target := fixture.targets[floori(float(tick)/32) % fixture.targets.size()].position
	var pixel: Vector2 = s.room.camera.unproject_position(target)
	var pulse: bool = tick-last_pulse >= 154 and p.position.z < -1.25 and s.resources.energy >= 32
	if pulse:
		last_pulse = tick
	var dash: bool = tick%300 == 200 and p.position.z > -2 and p.position.z < 1
	p.set_replay_input(Vector2(0,direction),pixel,true,tick%150<90,dash,pulse)
	tick += 1


func record(file_name: String, data: Variant) -> void:
	var file := FileAccess.open(folder.path_join(file_name),FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"",true,true)+"\n")
	file.close()


func release_cycles() -> void:
	for i in 12:
		create_session()
		var s = controller.session
		var account = s.resources
		var old: WeakRef = weakref(s.room)
		var shield: WeakRef = weakref(fixture.targets[0])
		var combat: WeakRef = weakref(s.combat)
		fixture.step()
		await physics_frame
		await physics_frame
		fixture = null
		controller.free()
		controller = null
		await process_frame
		await process_frame
		var row := {"cycle":i+1,"old_room_gone":old.get_ref()==null,"shield_gone":shield.get_ref()==null,
			"combat_gone":combat.get_ref()==null,"account_closed":not account.active,
			"nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			"orphans":int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
			"static_bytes":OS.get_static_memory_usage()}
		if not row.old_room_gone or not row.shield_gone or not row.combat_gone or not row.account_closed or row.orphans:
			errors.append("release " + str(i+1))
		releases.append(row)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	tier = args[1].to_int()
	cap = args[2].to_int()
	split_frames = args.size() >= 4
	headless = DisplayServer.get_name() == "headless"
	Engine.max_fps = cap
	create_session()
	controller.session.combat.resolved.connect(event)
	controller.session.resources.recorded.connect(resource_row)
	physics_frame.connect(feed)
	RenderingServer.frame_post_draw.connect(draw_stamp)
	if split_frames:
		process_frame.connect(process_stamp)
		RenderingServer.frame_pre_draw.connect(pre_stamp)
	while tick < WARMUP + SAMPLE:
		await process_frame
	RenderingServer.frame_post_draw.disconnect(draw_stamp)
	if split_frames:
		process_frame.disconnect(process_stamp)
		RenderingServer.frame_pre_draw.disconnect(pre_stamp)
	physics_frame.disconnect(feed)
	var cfg := {"tier":tier,"cap":Engine.max_fps,"engine":Engine.get_version_info().string,
		"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"msaa":root.msaa_3d,
		"client":[root.size.x,root.size.y],"texture":[root.get_texture().get_width(),root.get_texture().get_height()] if not headless else [],
		"screen_scale":DisplayServer.screen_get_scale(),"screen_refresh":DisplayServer.screen_get_refresh_rate(),
		"vsync_mode":DisplayServer.window_get_vsync_mode(),"headless":headless,"warmup":WARMUP,"physics_steps":ticks.size(),
		"shield_count":fixture.targets.size(),"live_target":LoadFixture.LIVE[tier],"hp":controller.session.combat.hp,
		"mission":controller.session.mission.status,"sampled_events":events.size(),"ledger_entries":ledger.size()}
	if not headless and (cfg.driver!="vulkan" or cfg.renderer!="forward_plus" or cfg.msaa!=Viewport.MSAA_4X
			or cfg.client!=[1920,1080] or cfg.texture!=cfg.client or frames.size()<100):
		errors.append("D02 configuration")
	if cfg.hp<1 or cfg.mission!="active" or ticks.size()!=SAMPLE:
		errors.append("live session coverage")
	var tick_file := FileAccess.open(folder.path_join("ticks.csv"),FileAccess.WRITE)
	tick_file.store_line("tick,step,seconds,x,z,speed,hp,energy,live,revision,progress,remaining_B,geometry_queries,graze_queries,parts_queries,parts_us,combat_us,view_us")
	for row: Array in ticks:
		tick_file.store_csv_line(PackedStringArray(row))
	tick_file.close()
	var frame_file := FileAccess.open(folder.path_join("frames.csv"),FileAccess.WRITE)
	frame_file.store_line("frame,end_us,interval_us")
	for i in range(1,frames.size()):
		frame_file.store_line("%d,%d,%d"%[i,frames[i],frames[i]-frames[i-1]])
	frame_file.close()
	if split_frames:
		var phases := FileAccess.open(folder.path_join("stages.csv"),FileAccess.WRITE)
		phases.store_line("frame,prev_post_draw_us,process_us,pre_draw_us,post_draw_us,physics_step,last_combat_us")
		for i in range(1,frames.size()):
			phases.store_csv_line(PackedStringArray([i,frames[i-1],stages[i][0],stages[i][1],frames[i],stages[i][2],stages[i][3]]))
		phases.close()
	record("events.json",events)
	record("ledger.json",ledger)
	if not headless:
		root.get_texture().get_image().save_png(folder.path_join("sample.png"))
	fixture = null
	controller.free()
	controller = null
	if tier == 1 and cap == 0:
		await release_cycles()
	record("result.json",{"config":cfg,"errors":errors,"releases":releases})
	quit(int(not errors.is_empty()))
