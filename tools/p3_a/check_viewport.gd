extends SceneTree

const MAIN := preload("res://main.tscn")
const DESIGN := Vector2(1920, 1080)

var failures: Array[String] = []
var samples: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


func xy(value: Vector2) -> Array:
	return [value.x, value.y]


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var main := MAIN.instantiate()
	root.add_child(main)
	for requested: Vector2i in [Vector2i(1152, 648), Vector2i(960, 720)]:
		root.size = requested
		for frame in 5:
			await RenderingServer.frame_post_draw
		measure(requested)
	main.free()
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	if report == null:
		quit(2)
		return
	report.store_string(JSON.stringify({"engine": Engine.get_version_info().string,
			"driver": RenderingServer.get_current_rendering_driver_name(),
			"samples": samples, "failures": failures}, "\t") + "\n")
	report.close()
	quit(0 if failures.is_empty() else 1)


func measure(requested: Vector2i) -> void:
	var client := Vector2(DisplayServer.window_get_size(root.get_window_id()))
	var visible := root.get_visible_rect()
	var texture := root.get_texture()
	var pixels := texture.get_image()
	var readback := pixels.get_size() if pixels != null else Vector2i.ZERO
	var final := root.get_final_transform()
	var screen := root.get_screen_transform()
	var upper_left := final * Vector2.ZERO
	var lower_right := final * DESIGN
	var expected_scale := minf(client.x / DESIGN.x, client.y / DESIGN.y)
	var expected_margin := (client - DESIGN * expected_scale) * 0.5
	var trailing_margin := client - lower_right
	var checks := {
		"standalone_vulkan": RenderingServer.get_current_rendering_driver_name() == "vulkan",
		"native_client": Vector2i(client) == requested and root.size == requested,
		"logical_visible_rect": visible == Rect2(Vector2.ZERO, DESIGN),
		"raster_readback": readback == Vector2i(DESIGN),
		"mapping_axes": final.x.is_equal_approx(Vector2(expected_scale, 0))
				and final.y.is_equal_approx(Vector2(0, expected_scale)),
		"centered_content": upper_left.distance_to(expected_margin) < 0.01
				and trailing_margin.distance_to(expected_margin) < 0.01,
	}
	for label: String in checks:
		if not checks[label]:
			failures.append("%s / %s" % [requested, label])
	samples.append({"requested_client": xy(requested), "native_client": xy(client),
			"window_origin": xy(root.position), "visible_origin": xy(visible.position),
			"visible_size": xy(visible.size), "texture_reported_size": xy(texture.get_size()),
			"gpu_readback_size": xy(readback), "final_basis": [xy(final.x), xy(final.y)],
			"final_top_left": xy(upper_left), "final_bottom_right": xy(lower_right),
			"screen_top_left": xy(screen * Vector2.ZERO), "screen_bottom_right": xy(screen * DESIGN),
			"margins_left_top_right_bottom": [upper_left.x, upper_left.y, trailing_margin.x, trailing_margin.y],
			"checks": checks})
