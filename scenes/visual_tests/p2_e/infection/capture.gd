extends SceneTree

# Capture the inspection's native battlefield viewport. Times are seconds on the
# same deterministic timeline used by its interactive playback.
const VIEW := "res://scenes/visual_tests/p2_e/infection/inspection.tscn"
const FPS := 60
var viewer
var output: String
var report := {"images": {}, "clips": {}, "fps": FPS}
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func select(name_string: String, variant: int = 0) -> void:
	viewer.select_exhibit(name_string)
	viewer.select_variant(variant)
	viewer.set_playing(false)


func pixel(x: float, z: float) -> Array:
	var pos: Vector2 = viewer.room.camera.unproject_position(Vector3(x, 0.0, z))
	return [pos.x, pos.y]


func read_frame() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return viewer.stage.get_texture().get_image()


func still(label: String, seconds := 0.0) -> void:
	viewer.sample_at(seconds)
	var img := await read_frame()
	var camera: Camera3D = viewer.room.camera
	var camera_pos := camera.global_position
	if img.save_png(output.path_join(label + ".png")) != OK:
		failures.append(label)
	report.images[label] = {
		"seconds": seconds, "size": [img.get_width(), img.get_height()],
		"room_size": [viewer.room.clear_columns, viewer.room.clear_rows],
		"camera_xyz": [camera_pos.x, camera_pos.y, camera_pos.z],
		"pitch_deg": camera.rotation_degrees.x, "vertical_fov": camera.fov,
		"origin_px": pixel(0, 0), "anchor_px": [pixel(-2, 0), pixel(2, 0)],
		"template_centers_px": [pixel(-8,-4), pixel(0,-4), pixel(8,-4), pixel(-5,4), pixel(5,4)],
		"floor_lineup_px": [pixel(-2.4,1), pixel(-1.15,1), pixel(0,1), pixel(1.15,1), pixel(2.4,1)],
		"test_east_px": pixel(1, 0), "mid_R2_px": pixel(0, 0.5),
		"gate_px": pixel(0, -floori(viewer.room.clear_rows * 0.5) - 1)
	}


func movie(label: String, duration: float) -> void:
	var folder := output.path_join(label)
	DirAccess.make_dir_recursive_absolute(folder)
	var frames := roundi(duration * FPS)
	for i in frames:
		viewer.sample_at(i / float(FPS))
		var img := await read_frame()
		if img.save_png(folder.path_join("%04d.png" % i)) != OK:
			failures.append(label + str(i))
			break
	report.clips[label] = {"frames": frames, "duration": duration, "first_t": 0, "last_t": (frames - 1) / float(FPS)}


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args[0].is_absolute_path() or DisplayServer.get_name() == "headless":
		push_error("Use Vulkan and -- <absolute output directory> capture|preview")
		quit(1)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	viewer = load(VIEW).instantiate()
	root.add_child(viewer)
	await process_frame
	report.device = RenderingServer.get_video_adapter_name()
	report.rendering_method = RenderingServer.get_current_rendering_method()
	report.engine = Engine.get_version_info().string
	select("templates")
	await still("templates", 0.3)
	for room_name in ["R2", "R3", "B"]:
		select(room_name)
		await still(room_name, 0.30)
	for size_index in [2, 3]:
		for kind in 3:
			select("materials", kind)
			viewer.set_room_size(size_index)
			viewer.set_entities(false)
			await still("mat-%d-%d" % [size_index, kind], 0.3)
			viewer.set_entities(true)
			await still("line-%d-%d" % [size_index, kind], 0.3)
	for variant in 2:
		select("anchors", variant)
		await still("anchor-" + str(variant), 0.3)
	for variant in 5:
		select("boundary", variant)
		await still("before-" + str(variant), 0.5)
		await still("pulse-" + str(variant), 0.83)
		await still("after-" + str(variant), 1.25)
	if args[1] == "capture":
		select("boundary", 4)
		await movie("whole", 1.8)
		select("recursive")
		await movie("recursive", 2.3)
		select("reinfection")
		await movie("reinfection", 5.6)
	report["errors"] = failures
	var file := FileAccess.open(output.path_join("raster.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  ") + "\n")
	file.close()
	viewer.free()
	await process_frame
	quit(int(not failures.is_empty()))
