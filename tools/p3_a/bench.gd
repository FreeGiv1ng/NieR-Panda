extends SceneTree
## Window-only test driver. The F5 entry has no dependency on this script.

const REFERENCE := Vector2i(1920, 1080)
const WARM_US := 3_000_000
const SAMPLE_US := 15_000_000
const MAIN := "res://main.tscn"
const SPEC := "res://scripts/world/room_spec.gd"

var output: String
var steady: Array[Dictionary] = []
var cycles: Array[Dictionary] = []
var checks := {}
var draws := 0


func _initialize() -> void:
	run.call_deferred()


func on_draw() -> void:
	draws += 1


func counters() -> Dictionary:
	return {
		"nodes": get_node_count(), "orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"engine_bytes": OS.get_static_memory_usage(),
		"video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	}


func settle() -> void:
	for i in 10:
		await RenderingServer.frame_post_draw


func launch(card: String) -> Node:
	var main: Node = load(MAIN).instantiate()
	if card == "B":
		var spec = load(SPEC).new()
		spec.card = &"B"
		main.initial_room = spec
	root.add_child(main)
	return main


func trial(label: String, card: String) -> void:
	var load_start := Time.get_ticks_usec()
	var main: Node
	if not card.is_empty():
		main = launch(card)
	var configure_us := Time.get_ticks_usec() - load_start
	await RenderingServer.frame_post_draw
	var first_draw_us := Time.get_ticks_usec() - load_start
	var camera := root.get_camera_3d()
	if main:
		var room: Node = main.get_node("Session").room
		checks[label + "_active_camera"] = is_instance_valid(room) and room.is_ancestor_of(camera)
		checks[label + "_cleaner"] = is_instance_valid(room) and room.has_node("Cleaner")
		checks[label + "_screenshot"] = root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK
	else:
		checks["empty_tree"] = camera == null and root.get_child_count() == 0
	var start_warm := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start_warm < WARM_US:
		await process_frame
	var stamps := PackedInt64Array()
	var draw_begin := draws
	var begin := Time.get_ticks_usec()
	var now := begin
	while now - begin < SAMPLE_US:
		await process_frame
		now = Time.get_ticks_usec()
		stamps.append(now)
	var drawn := draws - draw_begin
	var csv := FileAccess.open(output.path_join(label + ".csv"), FileAccess.WRITE)
	checks[label + "_csv"] = csv != null
	if csv:
		csv.store_line("frame,end_us,interval_us")
		var previous := begin
		for i in stamps.size():
			csv.store_line("%d,%d,%d" % [i + 1, stamps[i], stamps[i] - previous])
			previous = stamps[i]
		csv.close()
	checks[label + "_rendering"] = drawn == stamps.size() and root.mode != Window.MODE_MINIMIZED
	steady.append({"label": label, "card": card, "load_call_us": configure_us,
		"first_draw_us": first_draw_us, "warmup_us": begin - start_warm,
		"start_us": begin, "end_us": now, "frames": stamps.size(), "draw_callbacks": drawn,
		"focus_at_end": root.has_focus(), "counters": counters()})
	if main:
		main.queue_free()
		await settle()


func rebuild() -> void:
	var reference := counters()
	var retired := true
	var stable := true
	var warm_counts: Dictionary = {}
	for i in 12:
		var card := "R1" if i % 2 == 0 else "B"
		var start := Time.get_ticks_usec()
		var main := launch(card)
		var session: Node = main.get_node("Session")
		var old_room: WeakRef = weakref(session.room)
		var old_session: WeakRef = weakref(session)
		await RenderingServer.frame_post_draw
		var latency := Time.get_ticks_usec() - start
		var live := counters()
		var release_start := Time.get_ticks_usec()
		main.queue_free()
		await settle()
		var drained := counters()
		if i == 0:
			warm_counts = drained
		var released := old_room.get_ref() == null and old_session.get_ref() == null
		retired = retired and released
		stable = stable and drained.nodes == reference.nodes and drained.orphans == reference.orphans and drained.resources == warm_counts.resources
		cycles.append({"cycle": i + 1, "card": card, "first_draw_us": latency, "live": live,
			"after_10_draws_us": Time.get_ticks_usec() - release_start, "released": released, "drained": drained})
	checks["retired_rooms_and_sessions"] = retired
	checks["stable_warm_nodes_orphans_resources"] = stable


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	output = args[0]
	# Initialize the production window policy, then release the start room for
	# the empty viewport control. Keep this first load separate from warm trials.
	var cold_start := Time.get_ticks_usec()
	var cold_main := launch("R1")
	var cold_create_us := Time.get_ticks_usec() - cold_start
	await RenderingServer.frame_post_draw
	var cold_draw_us := Time.get_ticks_usec() - cold_start
	cold_main.queue_free()
	await settle()
	var adapter := RenderingServer.get_video_adapter_name()
	var config := {"engine": Engine.get_version_info().string, "adapter": adapter,
		"renderer": RenderingServer.get_current_rendering_method(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"client": [root.size.x, root.size.y], "viewport": [root.get_texture().get_width(), root.get_texture().get_height()],
		"msaa_enum": root.msaa_3d, "vsync_enum": DisplayServer.window_get_vsync_mode(),
		"max_fps": Engine.max_fps, "refresh_hz": DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()),
		"physics_hz": Engine.physics_ticks_per_second, "window_mode": root.mode, "pid": OS.get_process_id()}
	checks["D02_1080p_4x"] = ("5060" in adapter and config.renderer == "forward_plus"
		and config.driver == "vulkan" and root.size == REFERENCE and config.viewport == [1920, 1080]
		and root.msaa_3d == Viewport.MSAA_4X)
	RenderingServer.frame_post_draw.connect(on_draw)
	await trial("empty", "")
	await trial("M", "R1")
	await trial("XL", "B")
	await rebuild()
	RenderingServer.frame_post_draw.disconnect(on_draw)
	var file := FileAccess.open(output.path_join("probe.json"), FileAccess.WRITE)
	if not file:
		quit(4)
		return
	file.store_string(JSON.stringify({"config": config, "cold_M_create_us": cold_create_us,
		"cold_M_first_draw_us": cold_draw_us, "steady": steady, "cycles": cycles, "checks": checks}, "\t") + "\n")
	file.close()
	quit(3 if false in checks.values() else 0)
