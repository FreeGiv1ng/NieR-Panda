extends SceneTree
## Inspect the production depth test and exercise inspection controls through viewport input.

const SCENE := preload("res://scenes/visual_tests/p2_d/inspection.tscn")
var demo
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func require(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	root.push_input(event, true)


func grab(area: Rect2i) -> Image:
	for i in 5:
		await RenderingServer.frame_post_draw
	return demo.stage.get_texture().get_image().get_region(area)


func changed(a: Image, b: Image) -> int:
	var count := 0
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				count += 1
	return count


func run() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().size() != 1:
		quit(1)
		return
	demo = SCENE.instantiate()
	root.add_child(demo)
	demo.automatic = false
	await process_frame
	demo.focused = true
	press(KEY_4)
	press(KEY_N)
	press(KEY_S)
	press(KEY_SPACE)
	press(KEY_PERIOD)
	require(demo.selection == 4 and demo.variant == 1 and demo.slow and not demo.playing
		and is_equal_approx(demo.elapsed, 0.012), "selection, speed, pause and single step")
	press(KEY_L)
	press(KEY_B)
	press(KEY_V)
	require(demo.looping and demo.basic and demo.cleaner.marker.visible, "loop, basic and marker")
	press(KEY_V)
	press(KEY_B)
	press(KEY_7)
	demo.advance_time(5)
	require(not demo.playing and not demo.cleaner.craft.visible, "death stays empty in loop mode")
	press(KEY_R)
	require(demo.cleaner.craft.visible and demo.elapsed == 0, "manual reset")
	press(KEY_TAB)
	require(demo.selection == 8, "return to combined")
	press(KEY_4)
	# Artificial placement entirely within the opaque near wall is a render probe.
	var actor = demo.cleaner
	actor.reset_demo(Vector3(4, 0, 9))
	actor.begin_dash(1)
	actor.advance(0.09)
	var center: Vector2 = demo.room.camera.unproject_position(actor.core.global_position)
	var area := Rect2i(Vector2i(center) - Vector2i(135, 56), Vector2i(178, 112))
	var walls: Node3D = demo.room.get_node("Walls")
	var closed_on := await grab(area)
	actor.hide()
	var closed_off := await grab(area)
	walls.hide()
	var open_off := await grab(area)
	actor.show()
	var open_on := await grab(area)
	var hidden_delta := changed(closed_on, closed_off)
	var visible_delta := changed(open_on, open_off)
	require(hidden_delta == 0 and visible_delta > 50, "depth probe with visible positive control")
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if output == null:
		quit(1)
		return
	output.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),
		"viewport":[demo.stage.size.x,demo.stage.size.y], "sample_s":0.09,
		"comparison_crop":[area.position.x,area.position.y,area.size.x,area.size.y],
		"wall_present_changed_pixels":hidden_delta,"wall_removed_changed_pixels":visible_delta,
		"failures":failures}, "  ") + "\n")
	print("P2D_DISPLAY ", hidden_delta, " / ", visible_delta, " failures=", failures)
	quit(int(not failures.is_empty()))
