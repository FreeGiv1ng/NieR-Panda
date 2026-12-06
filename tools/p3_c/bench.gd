extends SceneTree

const MAIN := preload("res://main.tscn")
const LAB := preload("res://tools/p3_c/lab.tscn")
const FIXTURE := preload("res://tools/p3_c/fixture_shots.gd")
const PERIOD_US := 8_000_000
const WARMUP_US := 2_000_000

var out: String
var main: Node
var load_count := 0
var spawned := 0
var exited := 0
var cancelled := 0
var ticks: Array[PackedInt64Array] = []
var sampling := false
var checks := {}
var trials := {}
var cycles: Array = []

func _initialize() -> void:
	run.call_deferred()

func count_event(e: Dictionary) -> void:
	if e.type == "exit":
		exited += 1
	elif e.type == "cancel":
		cancelled += 1

func feed() -> void:
	if not is_instance_valid(main) or load_count <= 0:
		return
	var session = main.session
	var world = session.combat
	if sampling:
		ticks.append(PackedInt64Array([session.physics_step, world.shots.size(), world.last_checks,
			world.last_step_usec, spawned, exited, cancelled]))
	while world.shots.size() < load_count:
		var lane := floori(spawned / 3.0) % 11
		var z := -5.5 + lane * 0.68
		var at: float = session.logic_seconds
		var kind := spawned % 3
		if kind == 0:
			FIXTURE.player(world, Vector3(-8.5, 0.58, z), Vector3.RIGHT, at)
		else:
			world.spawn_shot("y" if kind == 1 else "n", Vector3(8.5, 0.58, z), Vector3.LEFT, at)
		spawned += 1

func launch() -> void:
	main = MAIN.instantiate()
	root.add_child(main)
	main.session.combat.resolved.connect(count_event)

func settle() -> void:
	for i in 10:
		await RenderingServer.frame_post_draw

func counters() -> Dictionary:
	return {"nodes": get_node_count(), "orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"bytes": OS.get_static_memory_usage()}

func trial(label: String, population: int) -> void:
	launch()
	spawned = 0
	exited = 0
	cancelled = 0
	load_count = population
	var begin := Time.get_ticks_usec()
	while Time.get_ticks_usec() - begin < WARMUP_US:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label + ".png"))
	ticks.clear()
	sampling = true
	var stamps := PackedInt64Array()
	begin = Time.get_ticks_usec()
	stamps.append(begin)
	while stamps[-1] - begin < PERIOD_US:
		await RenderingServer.frame_post_draw
		stamps.append(Time.get_ticks_usec())
	sampling = false
	load_count = 0
	var f := FileAccess.open(out.path_join(label + ".csv"), FileAccess.WRITE)
	f.store_line("frame,end_us,interval_us")
	for i in range(1, stamps.size()):
		f.store_line("%d,%d,%d" % [i, stamps[i], stamps[i] - stamps[i-1]])
	f.close()
	f = FileAccess.open(out.path_join(label + "-ticks.csv"), FileAccess.WRITE)
	f.store_line("tick,live,checks,step_us,spawned_total,exit_total,cancel_total")
	for row in ticks:
		f.store_line("%d,%d,%d,%d,%d,%d,%d" % Array(row))
	f.close()
	trials[label] = {"desired_live": population, "ticks": ticks.size(), "frames": stamps.size() - 1,
		"spawned": spawned, "exited": exited, "cancelled": cancelled, "counters": counters(),
		"live_at_end": main.session.combat.shots.size(), "hp": main.session.combat.hp}
	checks[label + "_genuine_combat"] = exited > population and cancelled > 0 and ticks.size() >= 250 and main.session.combat.hp == 5
	main.queue_free()
	main = null
	await settle()

func recycle() -> void:
	var baseline: Dictionary
	for i in 12:
		launch()
		load_count = 32
		for frame in 5:
			await physics_frame
		load_count = 0
		var world = main.session.combat
		var count: int = world.shots.size()
		var pellet: WeakRef = weakref(world.shots.values()[0].view)
		var room: WeakRef = weakref(main.session.room)
		var combat: WeakRef = weakref(world)
		var live := counters()
		main.queue_free()
		main = null
		await settle()
		var drained := counters()
		if i == 0:
			baseline = drained
		var released: bool = pellet.get_ref() == null and room.get_ref() == null and combat.get_ref() == null
		checks["cycle_%02d" % (i+1)] = released and count > 0 and drained.nodes == baseline.nodes and drained.orphans == 0 and drained.resources == baseline.resources
		cycles.append({"cycle": i+1, "live_shots": count, "before": live, "drained": drained, "released": released})

func lab_key(lab: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	lab._unhandled_key_input(event)

func compare_policies(lab: Node) -> void:
	lab_key(lab, KEY_4)
	var cases := []
	for i in 3:
		for code: Key in [KEY_F, KEY_G]:
			lab_key(lab, code)
			for step_index in 12:
				await physics_frame
			await RenderingServer.frame_post_draw
			var value: int = lab.session.combat.targets.target.hp
			var tag: String = "%s_%s" % [lab.CANDIDATES[i], "side" if code == KEY_F else "inside"]
			checks["lab_" + tag] = value == ([10,9,10][i] if code == KEY_F else [9,9,10][i]) and lab.exits == 1
			cases.append({"case": tag, "hp": value, "exit_count": lab.exits, "feedback": lab.last_result})
			if code == KEY_F and i < 2:
				root.get_texture().get_image().save_png(out.path_join(tag + ".png"))
		lab_key(lab, KEY_Q)
	trials["lab_d03"] = cases

func defeat_pose(lab: Node) -> void:
	lab_key(lab, KEY_4)
	lab_key(lab, KEY_T)
	var session = lab.session
	var world = session.combat
	var start: Transform3D = lab.body.global_transform
	var player: Vector3 = session.room.get_node("Cleaner").global_position
	var origin := Vector3(player.x + 0.7825, 0.58, player.z)
	world.spawn_shot("n", origin, Vector3.LEFT, session.logic_seconds, 5.0, 5)
	for i in 3:
		await physics_frame
	await RenderingServer.frame_post_draw
	var dt := 1.0 / Engine.physics_ticks_per_second
	var end := Transform3D(Basis(Vector3.UP, 0.65 * sin(dt)), Vector3(-1 + sin(dt * 0.75), 0, -2))
	var visible: Transform3D = lab.body.global_transform
	var settled: Transform3D = world.targets.target.pose
	var expected := start.interpolate_with(end, world.failed_at / dt)
	checks["lab_rendered_failed_pose"] = world.failed and world.failed_at > 0 and world.failed_at < dt and visible.is_equal_approx(settled) and visible.is_equal_approx(expected) and not visible.is_equal_approx(end)
	trials["fail_pose"] = {"failed_at": world.failed_at, "step_end": dt, "first_x": start.origin.x,
		"visible_x": visible.origin.x, "settled_x": settled.origin.x, "expected_x": expected.origin.x, "step_end_x": end.origin.x,
		"visible_yaw": visible.basis.get_euler().y, "settled_yaw": settled.basis.get_euler().y, "step_end_yaw": end.basis.get_euler().y}

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	var lab: Node = LAB.instantiate()
	root.add_child(lab)
	# Exercise all user-selectable fixtures in the GPU build before the samples.
	for i in 5:
		lab.mode = i
		lab._restart()
		if i == 2:
			checks["overlap_target"] = lab.session.combat.targets.has("target")
		if i in [3, 4]:
			lab._diagnostics()
		for j in 24:
			await physics_frame
		if i in [3, 4]:
			checks["lab_fixture_%d" % i] = lab.exits > 0
	await compare_policies(lab)
	await defeat_pose(lab)
	lab.queue_free()
	await settle()
	physics_frame.connect(feed)
	await trial("reference", 36)
	await trial("stress", 80)
	await recycle()
	physics_frame.disconnect(feed)
	var cfg := {"adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "msaa": root.msaa_3d,
		"client": [root.size.x, root.size.y], "viewport": [root.get_texture().get_width(),root.get_texture().get_height()],
		"refresh_hz": DisplayServer.screen_get_refresh_rate(), "physics_hz": Engine.physics_ticks_per_second,
		"vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps, "engine": Engine.get_version_info().string}
	checks["1080p_forward_4x"] = cfg.client == [1920,1080] and cfg.viewport == cfg.client and cfg.driver == "vulkan" and cfg.renderer == "forward_plus" and cfg.msaa == Viewport.MSAA_4X
	var f := FileAccess.open(out.path_join("probe.json"), FileAccess.WRITE)
	f.store_line(JSON.stringify({"config": cfg, "trials": trials, "checks": checks, "cycles": cycles}, "\t"))
	f.close()
	quit(3 if false in checks.values() else 0)
