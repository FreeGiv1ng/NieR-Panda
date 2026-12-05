extends SceneTree

const SCENE := preload("res://scenes/visual_tests/p2_c/inspection.tscn")
var failures: Array[String] = []
var output := ""
var gallery
var viewport: SubViewport


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func capture(filename: String) -> Image:
	for i in 6:
		await RenderingServer.frame_post_draw
	var frame := viewport.get_texture().get_image()
	if not output.is_empty():
		check(frame.save_png(output.path_join(filename)) == OK, "保存 " + filename)
	return frame


func press(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.pressed = true
	root.push_input(key, true)


func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("需要真实图形设备。")
		quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
	var inspection := SCENE.instantiate()
	root.add_child(inspection)
	current_scene = inspection
	await process_frame
	# 自动检查通过窗口输入分发路径发送按键，人工焦点专项记录沿用 P2-B。
	inspection.focused = true
	viewport = inspection.get_node("Stage")
	gallery = viewport.get_node("Room/Gallery")
	var camera := viewport.get_camera_3d()
	check(viewport.size == Vector2i(1920, 1080) and viewport.msaa_3d == Viewport.MSAA_4X, "1080p、4× MSAA")
	check(is_equal_approx(camera.rotation_degrees.x, -68.0) and is_equal_approx(camera.fov, 34.5), "M 房机位")
	check(RenderingServer.get_current_rendering_method() == "forward_plus", "Forward+")
	inspection.hud.set_reticle(Vector2(1120, 585))
	check(gallery.models.size() == 5 and gallery.rounds.size() == 9, "综合试样数量")
	for i in 120:
		await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	for i in 240:
		await RenderingServer.frame_post_draw
	var ms := (Time.get_ticks_usec() - start) / 240000.0
	var result := {
		"engine": Engine.get_version_info().string,
		"device": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"vsync": DisplayServer.window_get_vsync_mode(),
		"viewport": [viewport.size.x, viewport.size.y], "msaa_samples": 4,
		"combined_static": {
			"models": 5, "rounds": 9, "warmup_frames": 120, "frames": 240,
			"mean_wall_clock_ms": snappedf(ms, 0.001), "mean_fps": snappedf(1000.0 / ms, 0.01),
			"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			"video_memory_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
			"resource_count": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
		}
	}
	await capture("combined.png")
	press(KEY_2)
	check(gallery.models.size() == 1 and gallery.rounds.is_empty(), "机体单独展示")
	check(not gallery.references.visible, "诊断圈默认隐藏")
	await capture("cleaner.png")
	press(KEY_V)
	check(gallery.references.visible, "诊断圈可单独切换")
	await capture("references.png")
	press(KEY_V)
	press(KEY_R)
	check(is_equal_approx(gallery.models[0].rotation.y, PI / 4), "机体旋转")
	await capture("cleaner-45.png")
	press(KEY_3)
	check(gallery.models.size() == 16 and gallery.rounds.is_empty(), "四种外观、四种朝向")
	await capture("families.png")
	press(KEY_4)
	check(gallery.models.is_empty() and gallery.rounds.size() == 9, "三类弹丸对照")
	await capture("rounds.png")
	press(KEY_5)
	check(gallery.playing and gallery.rounds.size() == 3, "动态路线启动")
	press(KEY_SPACE)
	check(not gallery.playing, "暂停")
	gallery.set_motion_time(0.5)
	await capture("motion-a.png")
	var starts: Array[Vector3] = []
	for round_instance in gallery.rounds:
		starts.append(round_instance.position)
	gallery.set_motion_time(0.75)
	var speeds := []
	for i in 3:
		var displacement: Vector3 = gallery.rounds[i].position - starts[i]
		var speed := displacement.x / 0.25
		speeds.append(speed)
		check(displacement.is_equal_approx(Vector3.RIGHT * [4.0, 1.25, 1.25][i]), "真实轨迹 %d" % i)
	await capture("motion-b.png")
	result.motion = {"sample_seconds": [0.5, 0.75], "measured_speed_units_per_s": speeds,
		"enemy_center_separation": gallery.rounds[2].position.distance_to(gallery.rounds[1].position)}
	press(KEY_5)
	check(gallery.playing and is_zero_approx(gallery.elapsed), "动态重置")
	press(KEY_1)
	check(not gallery.playing and gallery.models.size() == 5, "回到综合展示")
	check(gallery.find_children("*", "CollisionObject3D", true, false).is_empty(), "展示无碰撞对象")
	press(KEY_6)
	await process_frame
	await process_frame
	var wall_control := current_scene.get_node_or_null("WallTest")
	check(wall_control != null, "从综合展示进入近墙专项")
	if wall_control:
		press(KEY_W)
		check(wall_control.moving, "启动近墙运动")
		press(KEY_SPACE)
		check(wall_control.paused, "暂停近墙运动")
		press(KEY_TAB)
		await process_frame
		await process_frame
		check(current_scene != null and current_scene.scene_file_path == SCENE.resource_path, "从近墙专项返回综合展示")
	result.failures = failures
	print("P2C_GALLERY ", JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
