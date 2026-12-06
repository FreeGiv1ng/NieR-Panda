extends SceneTree
## Real wall-clock frame intervals. No frame capture, physics-step or video clock.
const PROBE := "res://scenes/visual_tests/p2_f/inspection.tscn"

func _initialize() -> void:
	run.call_deferred()

var fragment_batches: Array = []

func submitted_fragments() -> int:
	var count := 0
	for batch in fragment_batches:
		if batch.is_visible_in_tree() and batch.multimesh != null:
			var visible_count: int = batch.multimesh.visible_instance_count
			count += batch.multimesh.instance_count if visible_count < 0 else visible_count
	return count

func snapshot(view: Node) -> Dictionary:
	var rid: RID = view.view.stage.get_viewport_rid()
	return {"at_us": Time.get_ticks_usec(),
		"stage_render_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(rid),
		"stage_render_gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(rid),
		"process_previous_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000,
		"shared_effect_fragment_instances":submitted_fragments(),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"instances": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"visible_shots": view.get_shot_counts(), "resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"nodes": get_node_count(), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"engine_static_bytes": OS.get_static_memory_usage(),
		"video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}

func save(path: String, data: Variant) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t") + "\n")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var seconds := float(args[1])
	var repeats := int(args[2])
	var caps := [0, 60]
	var quiet_anchors := args.size() > 3 and args[3] == "quiet-anchors"
	if quiet_anchors:
		caps = [0]
	var sync_control := args.size() > 3 and args[3] == "vsync-control"
	if sync_control:
		caps = [60]
	var warmup := 5.0
	root.unfocusable = true
	var sync_mode := DisplayServer.VSYNC_ENABLED if sync_control else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(sync_mode)
	var before := Time.get_ticks_usec()
	var scene := load(PROBE) as PackedScene
	var view = scene.instantiate()
	root.add_child(view)
	view.set_process_input(false)
	await RenderingServer.frame_post_draw
	var initial_ms := (Time.get_ticks_usec() - before) / 1000.0
	var stage: SubViewport = view.view.stage
	RenderingServer.viewport_set_measure_render_time(stage.get_viewport_rid(), true)
	var config := {"engine": Engine.get_version_info().string, "adapter": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"client": [root.size.x,root.size.y], "stage": [stage.size.x,stage.size.y], "msaa_enum":stage.msaa_3d,
		"vsync_enum": DisplayServer.window_get_vsync_mode(), "initial_load_to_draw_ms": initial_ms,
		"warmup_seconds": warmup, "seconds_per_trial": seconds, "repeats": repeats}
	save(out.path_join("config.json"), config)
	if root.size != Vector2i(1920,1080) or stage.size != Vector2i(1920,1080) or stage.msaa_3d != Viewport.MSAA_4X or config.renderer != "forward_plus" or config.driver != "vulkan" or not "5060" in config.adapter or config.vsync_enum != sync_mode:
		printerr("F3 config mismatch ", config)
		quit(2)
		return
	for rep in repeats:
		for cap in caps:
			Engine.max_fps = cap
			for n in (6 if rep == 0 else 5):
				if quiet_anchors and n > 1:
					continue
				var level := 5 if n == 5 else (n + rep * 2) % 5
				if sync_control and (level == 5 or (rep > 0 and level != 3)):
					continue
				var changed := Time.get_ticks_usec()
				if level == 5:
					view.set_single_fx()
				else:
					view.set_load_level(level)
				view.replay()
				RenderingServer.viewport_set_measure_render_time(view.view.stage.get_viewport_rid(), true)
				await RenderingServer.frame_post_draw
				var switch_ms := (Time.get_ticks_usec() - changed) / 1000.0
				fragment_batches.clear()
				for batch in view.find_children("*","MultiMeshInstance3D",true,false):
					if batch.get_script() != null and batch.get_script().resource_path == "res://assets/effects/p2_d/fragments.gd":
						fragment_batches.append(batch)
				while Time.get_ticks_usec() - changed < warmup * 1000000:
					await process_frame
				view.replay()
				await process_frame
				var stamps := PackedInt64Array()
				var expected_view: int = view.view.get_instance_id()
				var expected_mode: String = view.mode
				var samples := []
				var begin := Time.get_ticks_usec()
				stamps.append(begin)
				var next_monitor := begin + 1000000
				while stamps[-1] - begin < seconds * 1000000:
					await process_frame
					var now := Time.get_ticks_usec()
					stamps.append(now)
					if view.view.get_instance_id()!=expected_view or view.mode!=expected_mode or not view.playing or (level<5 and view.level!=level) or root.mode==Window.MODE_MINIMIZED:
						save(out.path_join("invalid-window.json"),{"cap":cap,"level":level,"repeat":rep+1,"frame":stamps.size(),"mode":view.mode})
						printerr("Measurement fixture changed during sampling")
						quit(3)
						return
					if now >= next_monitor:
						samples.append(snapshot(view))
						next_monitor += 1000000
				var id := "r%d-cap%d-load%d" % [rep+1,cap,level]
				var file := FileAccess.open(out.path_join(id + ".csv"), FileAccess.WRITE)
				file.store_line("frame,timestamp_us,interval_us")
				for i in range(1, stamps.size()):
					file.store_line("%d,%d,%d" % [i, stamps[i], stamps[i] - stamps[i-1]])
				file.close()
				save(out.path_join(id+".json"), {"cap":cap,"level":level,"repeat":rep+1,"start_us":begin,
					"switch_to_first_draw_ms":switch_ms,"mode":expected_mode,"window_and_view_guard_frames":stamps.size()-1,"metrics":samples})
				print(id, " frames=",stamps.size()-1)
	view.free()
	await process_frame
	quit()

