extends SceneTree
## Run after import, in a standalone Forward+ window. Pass the JSON output path after --.
const INSPECTION := preload("res://scenes/visual_tests/p2_d/inspection.tscn")
const STEP := 1.0 / 60.0
const CYCLES := 100
var fixture
var failures: Array[String] = []
var report := {}


func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures.append(label)


func frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw


func run() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().size() != 1:
		push_error("A rendered viewport and one output filename are required")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	fixture = INSPECTION.instantiate()
	root.add_child(fixture)
	fixture.automatic = false
	var stage: SubViewport = fixture.stage
	RenderingServer.viewport_set_measure_render_time(stage.get_viewport_rid(), true)
	report["device"] = RenderingServer.get_video_adapter_name()
	report["engine"] = Engine.get_version_info().string
	report["cpu"] = OS.get_processor_name().strip_edges()
	report["ram_bytes"] = OS.get_memory_info().get("physical")
	report["environment"] = {"stage_px": [stage.size.x, stage.size.y],
		"client_px": [root.size.x, root.size.y], "renderer": RenderingServer.get_current_rendering_method(),
		"msaa_3d": int(stage.msaa_3d), "vsync": int(DisplayServer.window_get_vsync_mode()),
		"engine_max_fps": Engine.max_fps}
	verify(stage.size == Vector2i(1920, 1080) and stage.msaa_3d == Viewport.MSAA_4X,
			"D02 viewport or MSAA differs")
	verify(RenderingServer.get_current_rendering_method() == "forward_plus", "Forward+ required")
	verify(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "Cannot disable VSync")

	# Warm both fixture setups and Godot resource/shader caches before the comparison.
	for id: int in [4, 8, 4, 8]:
		fixture.select_demo(id)
		fixture.advance_time(0.45)
		for i in 48:
			fixture.advance_time(STEP)
			await frame()
	fixture.select_demo(4)
	for i in 12:
		await frame()
	var initial := snapshot()
	report["initial_idle"] = initial
	report["single_dash_ms"] = await distribution(4)
	report["combined_ms"] = await distribution(8)
	fixture.select_demo(4)
	fixture.advance_time(0.52)
	await frame()
	report["single_at_520ms"] = snapshot()
	fixture.select_demo(8)
	var lifetime_peaks := {}
	for i in ceili(fixture.end_time() / STEP):
		fixture.advance_time(STEP)
		await frame()
		var current := snapshot()
		for key in current:
			lifetime_peaks[key] = maxi(int(lifetime_peaks.get(key, 0)), int(current[key]))
	report["combined_independent_maxima_at_60hz"] = lifetime_peaks

	# Include reset in flight and normal expiry; count only identical idle setups for leak checks.
	var checkpoints := []
	var maxima := {}
	for cycle in CYCLES:
		fixture.select_demo(8)
		fixture.advance_time(0.52)
		await frame()
		var burst := snapshot()
		for key in burst:
			maxima[key] = maxi(int(maxima.get(key, 0)), int(burst[key]))
		if cycle == 0:
			report["combined_at_520ms"] = burst
		if cycle % 2 == 0:
			fixture.advance_time(4.0)
			await frame()
			verify(fixture.events.stats().active_effects == 0 and fixture.cleaner.active_effects() == 0,
					"Normal expiry retained an effect on cycle %d" % (cycle + 1))
		fixture.select_demo(4)
		await frame()
		if cycle + 1 in [1, 25, 50, 75, CYCLES]:
			var now := snapshot()
			now["cycle"] = cycle + 1
			checkpoints.append(now)
	report["high_water_across_100_bursts_at_520ms"] = maxima
	report["idle_checkpoints"] = checkpoints
	for i in 60:
		await frame()
	var final := snapshot()
	report["stable_idle"] = final
	for key in ["active_effects", "configured", "submitted", "tree_nodes", "scene_meshes",
			"scene_materials", "scene_multimeshes", "orphan_nodes", "engine_resources"]:
		verify(initial[key] == final[key], "Baseline mismatch for " + key)
	verify(maxima.active_effects >= 8 and maxima.configured <= 512 and maxima.submitted <= maxima.configured,
			"Combined effect count or standard particle budget")
	verify(maxima.engine_draw_calls > 0 and maxima.stage_visible_primitives > 0,
			"Renderer counters are unavailable")
	report["failures"] = failures
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if file == null:
		push_error("Cannot save load report")
		quit(1)
		return
	file.store_string(JSON.stringify(report, "  ") + "\n")
	print("P2-D load checks: ", failures, " single=", report.single_dash_ms,
			" combined=", report.combined_ms)
	quit(0 if failures.is_empty() else 1)


func distribution(id: int) -> Dictionary:
	# 30 launches x 10 active rendered frames. Preparation and first render precede timing.
	# Do not read the GPU backbuffer, enumerate the scene or calculate statistics in the interval.
	var samples: Array[float] = []
	var gpu_samples: Array[float] = []
	var viewport: RID = fixture.stage.get_viewport_rid()
	for cycle in 30:
		fixture.select_demo(id)
		fixture.advance_time(0.45)
		await frame()
		for i in 10:
			var start := Time.get_ticks_usec()
			fixture.advance_time(STEP)
			await frame()
			samples.append((Time.get_ticks_usec() - start) / 1000.0)
			gpu_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	verify(gpu_samples.max() > 0.0, "Viewport GPU timestamp unavailable")
	return {"wall_between_post_draw_callbacks_ms": percentiles(samples),
		"latest_stage_gpu_timestamp_ms": percentiles(gpu_samples)}


func percentiles(samples: Array[float]) -> Dictionary:
	samples.sort()
	verify(samples.size() == 300 and samples[0] > 0, "Invalid frame sample count or duration")
	return {"n": samples.size(), "p50": samples[149], "p95": samples[284],
		"p99": samples[296], "max": samples.back(), "min": samples[0]}


func snapshot() -> Dictionary:
	var fields: Array[Node] = fixture.find_children("*", "MultiMeshInstance3D", true, false)
	var submitted := 0
	var configured := 0
	var meshes := {}
	var materials := {}
	var batches := {}
	for node: MultiMeshInstance3D in fields:
		if node.multimesh == null:
			continue
		batches[node.multimesh.get_instance_id()] = true
		configured += node.multimesh.instance_count
		submitted += node.multimesh.visible_instance_count if node.multimesh.visible_instance_count >= 0 else node.multimesh.instance_count
		if node.multimesh.mesh != null:
			count_mesh(node.multimesh.mesh, meshes, materials)
	for part: MeshInstance3D in fixture.find_children("*", "MeshInstance3D", true, false):
		if part.mesh != null:
			count_mesh(part.mesh, meshes, materials)
			for surface in part.mesh.get_surface_count():
				var active := part.get_active_material(surface)
				if active != null:
					materials[active.get_instance_id()] = true
	var stage: SubViewport = fixture.stage
	return {"active_effects": fixture.events.stats().active_effects + fixture.cleaner.active_effects(),
		"configured": configured, "submitted": submitted, "tree_nodes": get_node_count(),
		"scene_meshes": meshes.size(), "scene_materials": materials.size(), "scene_multimeshes": batches.size(),
		"engine_resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"orphan_nodes": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"engine_draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"stage_visible_draw_calls": stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"stage_visible_primitives": stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"engine_primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"render_video_memory_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}


func count_mesh(mesh: Mesh, meshes: Dictionary, materials: Dictionary) -> void:
	if meshes.has(mesh.get_instance_id()):
		return
	meshes[mesh.get_instance_id()] = true
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		if material != null:
			materials[material.get_instance_id()] = true
