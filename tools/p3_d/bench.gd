extends SceneTree

const MAIN := preload("res://main.tscn")
const LAB := preload("res://tools/p3_d/lab.tscn")
const WARMUP_US := 2_000_000
const PERIOD_US := 8_000_000
var out: String
var main: Node
var desired := 0
var graze_count := 0
var serial := 0
var stage := 0
var travel_sign := 1.0
var sampling := false
var counts := {}
var balances: Array = []
var ticks: Array = []
var checks := {}
var trials := {}
var cycles := []

func _initialize() -> void:
	run.call_deferred()

func counters() -> Dictionary:
	return {"nodes": get_node_count(), "orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "bytes": OS.get_static_memory_usage()}

func settle() -> void:
	for i in 12:
		await RenderingServer.frame_post_draw

func bind_world() -> void:
	main = MAIN.instantiate()
	root.add_child(main)
	main.session.room.get_node("Cleaner").set_replay_enabled(true)
	main.session.resources.recorded.connect(resource_event)
	main.session.combat.resolved.connect(combat_event)
	serial = 0
	stage = 0
	travel_sign = 1

func resource_event(row: Dictionary) -> void:
	if sampling:
		balances.append(row.duplicate())
		if row.accepted:
			increment(row.kind)

func increment(key: String) -> void:
	counts[key] = counts.get(key, 0) + 1

func combat_event(row: Dictionary) -> void:
	if not sampling:
		return
	if row.type == "exit":
		increment("exit_" + str(row.reason))
	elif row.type == "shot":
		increment("spawn_" + str(row.kind))
	elif row.type in ["graze_enter", "graze_reward", "graze_rejected"]:
		increment(row.type)
		if row.type == "graze_rejected":
			increment("rejected_" + str(row.reason))

func feed() -> void:
	if not is_instance_valid(main) or desired == 0:
		return
	var session = main.session
	var world = session.combat
	var player = session.room.get_node("Cleaner")
	var p: Vector3 = player.position
	if sampling:
		ticks.append([session.physics_step, p.x, p.z, int(world.shots.size()), world.last_checks,
			world.last_graze_queries, world.last_step_usec, session.resources.energy, balances.size(), counts.get("graze",0)])
	if world.failed:
		return
	var now: float = session.logic_seconds
	# Strafe between two measured positions and interleave a held-fire phase
	# with a release phase. Two fresh edges fit in each 3.5 second cycle.
	if p.x > 2.3:
		travel_sign = -1
	elif p.x < -4.3:
		travel_sign = 1
	player.set_replay_input(Vector2(travel_sign, 0), Vector2(1250, 430), true,
		stage % 210 < 88, stage % 210 == 14, stage % 210 == 106)
	# Repeated lanes at the real Y/N radius. Outer lanes survive the pulse;
	# a fresh mixed packet skims the player's actual path every 0.8 seconds.
	if stage % 48 == 0:
		var sign_x := 1.0 if p.x < 0 else -1.0
		for lane in graze_count:
			var z := p.z - 0.98 - (lane % 8) * 0.06
			var pos := Vector3(p.x + sign_x * (3.0 + (lane / 8) * 0.15), 0.58, z)
			world.spawn_shot("n" if lane % 2 else "y", pos, Vector3.LEFT * sign_x, now, 8.0)
	while world.shots.size() < desired:
		var side := 1.0 if serial % 2 else -1.0
		var pos := Vector3(side * 8.0, 0.58, -5.2 + (serial % 16) * 0.52)
		world.spawn_shot("y" if serial % 3 else "n", pos, Vector3.LEFT * side, now)
		serial += 1
	stage += 1

func trial(label: String, population: int, packet: int) -> void:
	bind_world()
	desired = population
	graze_count = packet
	var begin := Time.get_ticks_usec()
	while Time.get_ticks_usec() - begin < WARMUP_US:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label + ".png"))
	counts.clear()
	balances.clear()
	ticks.clear()
	sampling = true
	var stamps := PackedInt64Array([Time.get_ticks_usec()])
	while stamps[-1] - stamps[0] < PERIOD_US:
		await RenderingServer.frame_post_draw
		stamps.append(Time.get_ticks_usec())
	sampling = false
	desired = 0
	var f := FileAccess.open(out.path_join(label+"-frames.csv"), FileAccess.WRITE)
	f.store_line("frame,end_us,interval_us")
	for i in range(1, stamps.size()):
		f.store_line("%d,%d,%d" % [i, stamps[i], stamps[i]-stamps[i-1]])
	f.close()
	f = FileAccess.open(out.path_join(label+"-ticks.csv"), FileAccess.WRITE)
	f.store_line("tick,x,z,live,checks,graze_queries,step_us,energy,ledger_rows,graze_rewards")
	for row: Array in ticks:
		f.store_csv_line(PackedStringArray(row))
	f.close()
	f = FileAccess.open(out.path_join(label+"-ledger.jsonl"), FileAccess.WRITE)
	for row: Dictionary in balances:
		f.store_line(JSON.stringify(row,"",true,true))
	f.close()
	trials[label] = {"target_live":population,"packet":packet,"ticks":ticks.size(),"frames":stamps.size()-1,
		"counts":counts.duplicate(), "ledger_rows":balances.size(), "hp":main.session.combat.hp,
		"sample_seconds":(stamps[-1]-stamps[0])/1e6,"counters":counters()}
	checks[label+"_real_abilities"] = (counts.get("dash",0)>0 and counts.get("pulse",0)>0 and
		counts.get("graze",0)>0 and counts.get("shot",0)>0 and counts.get("exit_pulse",0)>0 and
		ticks.size()>300 and float(ticks[0][1]) != float(ticks[ticks.size()/2][1]))
	main.queue_free()
	main = null
	ticks.clear()
	balances.clear()
	await settle()

func recycle() -> void:
	var baseline := {}
	for i in 12:
		bind_world()
		desired = 32
		graze_count = 2
		for step_index in 18:
			await physics_frame
		desired = 0
		var old_room: WeakRef = weakref(main.session.room)
		var old_world: WeakRef = weakref(main.session.combat)
		var old_resource: WeakRef = weakref(main.session.resources)
		var old_shot: WeakRef = weakref(main.session.combat.shots.values()[0].view)
		var before := counters()
		main.queue_free()
		main = null
		await settle()
		var after := counters()
		if i == 0:
			baseline = after
		var released: bool = old_resource.get_ref()==null and old_room.get_ref()==null and old_world.get_ref()==null and old_shot.get_ref()==null
		checks["cycle_%02d" % i] = released and after.nodes==baseline.nodes and after.resources==baseline.resources and after.orphans==0
		cycles.append({"cycle":i+1,"before":before,"after":after,"released":released})

func lab_key(lab: Node, key: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	lab._unhandled_key_input(e)

func lab_smoke() -> void:
	var lab: Node = LAB.instantiate()
	root.add_child(lab)
	for i in 6:
		lab_key(lab, KEY_1 + i)
		for j in 4:
			await physics_frame
		checks["lab_%d" % (i+1)] = lab.mode == i and lab.session.active() and lab.session.resources.energy == 100
		if i == 2:
			for j in 3:
				lab_key(lab,KEY_Q)
				checks["lab_end_%d" % j] = lab.session.room.get_node("Cleaner").dash_end_mode == (j+1)%3
		if i == 3:
			lab_key(lab,KEY_F)
			checks["lab_mixed_ring"] = lab.session.combat.shots.size() >= 16
			var player: Node = lab.session.room.get_node("Cleaner")
			player.set_replay_enabled(true)
			player.set_replay_input(Vector2.ZERO,Vector2(1120,370),true,false,false,true)
			for j in 3:
				await physics_frame
			await RenderingServer.frame_post_draw
			checks["lab_pulse_cleared"] = lab.pulse_events == 1 and lab.pulse_exits > 0
			var disk: MeshInstance3D = lab.session.room.get_node_or_null("ReleaseField")
			checks["lab_release_field"] = (disk != null and disk.mesh is PlaneMesh
				and (disk.mesh as PlaneMesh).size.is_equal_approx(Vector2(9,9))
				and disk.global_position.distance_to(player.global_position + Vector3.UP * 0.048) < 0.001)
			root.get_texture().get_image().save_png(out.path_join("pulse-live.png"))
		if i == 4:
			lab_key(lab,KEY_F)
			lab_key(lab,KEY_G)
			lab_key(lab,KEY_T)
			checks["lab_graze_options"] = lab.session.combat.shots.size() >= 3
		if i == 5:
			var player: Node = lab.session.room.get_node("Cleaner")
			player.set_replay_enabled(true)
			player.set_replay_input(Vector2.RIGHT,Vector2(1120,370),true,true,true,true)
			for j in 20:
				await physics_frame
			checks["lab_paid_actions"] = lab.pulse_events == 1 and lab.session.resources.energy < 50 and lab.lines.size() > 0
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("lab.png"))
	lab.queue_free()
	await settle()

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	await lab_smoke()
	checks["all_lab_scenes_exercised"] = checks.has("lab_6") and checks.has("lab_end_2") and checks.has("lab_graze_options")
	physics_frame.connect(feed)
	await trial("reference", 32, 2)
	await trial("graze_density", 60, 20)
	await trial("stress", 96, 28)
	await recycle()
	physics_frame.disconnect(feed)
	var cfg := {"engine":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"msaa":root.msaa_3d,"client":[root.size.x,root.size.y],"texture":[root.get_texture().get_width(),root.get_texture().get_height()],
		"refresh_hz":DisplayServer.screen_get_refresh_rate(),"physics_hz":Engine.physics_ticks_per_second}
	checks["d02_config"] = cfg.client==[1920,1080] and cfg.client==cfg.texture and cfg.driver=="vulkan" and cfg.renderer=="forward_plus" and cfg.msaa==Viewport.MSAA_4X
	var f := FileAccess.open(out.path_join("probe.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"config":cfg,"checks":checks,"trials":trials,"cycles":cycles},"  ",true,true))
	f.close()
	quit(3 if false in checks.values() else 0)

