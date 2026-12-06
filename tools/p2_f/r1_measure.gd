extends SceneTree
## P2-F-R1. One window and one fixture per invocation. Write frame data after sampling.

const PROBE := "res://scenes/visual_tests/p2_f/inspection.tscn"
const SIZE := Vector2i(1920, 1080)
const WARMUP_US := 5_000_000

var pre_stamp := 0
var post_stamp := 0
var pre_count := 0
var post_count := 0


func _initialize() -> void:
	run.call_deferred()


func record_pre_draw() -> void:
	pre_stamp = Time.get_ticks_usec()
	pre_count += 1


func record_post_draw() -> void:
	post_stamp = Time.get_ticks_usec()
	post_count += 1


func write_json(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t") + "\n")
	file.flush()
	return file.get_error() == OK


func config(stage: SubViewport) -> Dictionary:
	var screen := DisplayServer.window_get_current_screen()
	return {
		"engine": Engine.get_version_info().string,
		"adapter": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"client": [root.size.x, root.size.y], "stage": [stage.size.x, stage.size.y],
		"msaa_enum": stage.msaa_3d, "vsync_enum": DisplayServer.window_get_vsync_mode(),
		"max_fps": Engine.max_fps, "window_mode": root.mode, "screen": screen,
		"refresh_hz": DisplayServer.screen_get_refresh_rate(screen),
		"low_processor_usage_mode": OS.low_processor_usage_mode
	}


func monitor(view: Node, stage: SubViewport) -> Dictionary:
	var rid := stage.get_viewport_rid()
	return {
		"at_us": Time.get_ticks_usec(), "visible_shots": view.get_shot_counts(),
		"stage_render_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(rid),
		"stage_render_gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(rid),
		"process_previous_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"nodes": get_node_count(), "focus": root.has_focus()
	}


func write_frames(path: String, begin: int, stamps: PackedInt64Array, pre: PackedInt64Array,
		post: PackedInt64Array, pre_hits: PackedInt64Array, post_hits: PackedInt64Array) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_line("frame,timestamp_us,interval_us,pre_draw_us,post_draw_us,pre_draw_count,post_draw_count")
	var previous := begin
	for i in stamps.size():
		file.store_line("%d,%d,%d,%d,%d,%d,%d" % [
			i + 1, stamps[i], stamps[i] - previous, pre[i], post[i], pre_hits[i], post_hits[i]])
		previous = stamps[i]
	file.flush()
	return file.get_error() == OK


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 7:
		printerr("Expected OUT_DIR ID LEVEL CAP VSYNC SECONDS REPEAT")
		quit(2)
		return
	var base := args[0].path_join(args[1])
	var level := args[2].to_int()
	var cap := args[3].to_int()
	var sync := args[4].to_int()
	var seconds := args[5].to_float()
	var repetition := args[6].to_int()
	if (not args[1].is_valid_filename() or not args[2].is_valid_int() or level not in [0, 3]
			or not args[3].is_valid_int() or cap not in [0, 60] or not args[4].is_valid_int()
			or sync not in [0, 1] or (cap == 0 and sync == 1) or not args[5].is_valid_float()
			or not is_finite(seconds) or seconds <= 0 or not args[6].is_valid_int() or repetition not in [1, 2, 3]):
		printerr("Invalid R1 trial parameters")
		quit(2)
		return
	for ext in [".csv", ".json", ".identity.json"]:
		if FileAccess.file_exists(base + ext):
			printerr("Trial exists: ", args[1])
			quit(2)
			return
	var identity := {"id": args[1], "pid": OS.get_process_id(), "main_tid": OS.get_main_thread_id(),
		"caller_tid": OS.get_thread_caller_id(), "hwnd": DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE),
		"epoch_s": Time.get_unix_time_from_system(),
		"at_us": Time.get_ticks_usec()}
	if not write_json(base + ".identity.json", identity):
		printerr("Cannot write identity file")
		quit(4)
		return
	root.unfocusable = true
	Engine.max_fps = cap
	var desired_sync := DisplayServer.VSYNC_ENABLED if sync == 1 else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(desired_sync)
	var view = (load(PROBE) as PackedScene).instantiate()
	root.add_child(view)
	view.set_process_input(false)
	view.set_load_level(level)
	view.replay()
	var stage: SubViewport = view.view.stage
	RenderingServer.viewport_set_measure_render_time(stage.get_viewport_rid(), true)
	await RenderingServer.frame_post_draw
	var actual := config(stage)
	var report := {"id": args[1], "level": level, "cap": cap, "vsync": sync,
		"repeat": repetition, "seconds_requested": seconds, "warmup_us": WARMUP_US,
		"identity": identity, "config": actual, "status": "invalid"}
	if (root.size != SIZE or stage.size != SIZE or stage.msaa_3d != Viewport.MSAA_4X
			or actual.driver != "vulkan" or actual.renderer != "forward_plus"
			or not "5060" in actual.adapter or actual.max_fps != cap
			or actual.vsync_enum != desired_sync or root.mode == Window.MODE_MINIMIZED):
		report.reason = "preflight configuration mismatch"
		write_json(base + ".json", report)
		printerr(report.reason, " ", actual)
		view.free()
		quit(3)
		return
	RenderingServer.frame_pre_draw.connect(record_pre_draw)
	RenderingServer.frame_post_draw.connect(record_post_draw)
	var warmup_begin := Time.get_ticks_usec()
	while Time.get_ticks_usec() - warmup_begin < WARMUP_US:
		await process_frame
	view.replay()
	var expected_view: int = view.view.get_instance_id()
	var stamps := PackedInt64Array()
	var pre := PackedInt64Array()
	var post := PackedInt64Array()
	var pre_hits := PackedInt64Array()
	var post_hits := PackedInt64Array()
	var metrics: Array[Dictionary] = []
	var passed_guard := 0
	await process_frame
	var begin := Time.get_ticks_usec()
	report.start_epoch_s = Time.get_unix_time_from_system()
	var last_pre_count := pre_count
	var last_post_count := post_count
	var next_monitor := begin + 1_000_000
	var now := begin
	while now - begin < seconds * 1_000_000:
		await process_frame
		now = Time.get_ticks_usec()
		stamps.append(now)
		pre.append(pre_stamp)
		post.append(post_stamp)
		pre_hits.append(pre_count - last_pre_count)
		post_hits.append(post_count - last_post_count)
		last_pre_count = pre_count
		last_post_count = post_count
		if (not is_instance_valid(view.view) or view.view.get_instance_id() != expected_view
				or view.mode != "load" or view.level != level or not view.playing or paused
				or view.is_processing_input() or not is_instance_valid(stage) or stage != view.view.stage
				or root.size != SIZE or stage.size != SIZE or stage.msaa_3d != Viewport.MSAA_4X
				or root.mode != actual.window_mode or Engine.max_fps != cap
				or DisplayServer.window_get_vsync_mode() != desired_sync
				or DisplayServer.window_get_current_screen() != actual.screen):
			report.reason = "runtime fixture/window/configuration changed"
			break
		passed_guard += 1
		if now >= next_monitor:
			metrics.append(monitor(view, stage))
			next_monitor += 1_000_000
	report.end_epoch_s = Time.get_unix_time_from_system()
	report.start_us = begin
	report.end_us = now
	report.frames = stamps.size()
	report.guard_frames = passed_guard
	report.metrics = metrics
	report.fixture_instance_id = expected_view
	report.warmup_actual_us = begin - warmup_begin
	if passed_guard == stamps.size() and now - begin >= seconds * 1_000_000:
		report.status = "complete"
	RenderingServer.frame_pre_draw.disconnect(record_pre_draw)
	RenderingServer.frame_post_draw.disconnect(record_post_draw)
	var wrote_csv := write_frames(base + ".csv", begin, stamps, pre, post, pre_hits, post_hits)
	var wrote_json := write_json(base + ".json", report)
	view.free()
	await process_frame
	if not wrote_csv or not wrote_json:
		printerr("Could not persist trial evidence")
		quit(4)
	elif report.status != "complete":
		printerr("Invalid R1 trial ", args[1])
		quit(3)
	else:
		print(args[1], " frames=", stamps.size())
		quit()
