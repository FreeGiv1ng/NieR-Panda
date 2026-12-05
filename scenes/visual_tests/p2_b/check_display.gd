extends SceneTree

# 数学映射与程序化事件检查。真实 Windows 客户区、焦点和鼠标另行验证。
const SCENE := preload("res://scenes/visual_tests/p2_b/inspection.tscn")
const SIZES := [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(960, 720),
		Vector2i(1720, 720), Vector2i(1001, 777), Vector2i(1721, 721)]
var failures: Array[String] = []
var samples: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


func require(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)


func run() -> void:
	var scene := SCENE.instantiate()
	root.add_child(scene)
	await process_frame
	for client: Vector2i in SIZES:
		scene.size = Vector2(client)
		var rect: Rect2 = scene.content_rect
		var center := rect.get_center()
		require(is_equal_approx(rect.size.aspect(), 16.0 / 9.0), "aspect " + str(client))
		require(rect.position == rect.position.round(), "integer first pixel " + str(client))
		var raster_end := rect.position + rect.size.round()
		var last_pixel := raster_end - Vector2.ONE
		var largest_error := 0.0
		for point: Vector2 in [center, rect.position, last_pixel,
				Vector2(rect.position.x, last_pixel.y), Vector2(last_pixel.x, rect.position.y)]:
			var mapped: Dictionary = scene.map_pointer(point)
			require(mapped.xz != null, "valid pixel " + str(point))
			if mapped.xz == null:
				continue
			var world := Vector3(mapped.xz[0], 0, mapped.xz[1])
			var back: Vector2 = scene.room.camera.unproject_position(world)
			largest_error = maxf(largest_error, back.distance_to(Vector2(mapped.content_xy[0], mapped.content_xy[1])))
		require(largest_error < 0.02, "round-trip error " + str(client))
		for point: Vector2 in [Vector2(rect.position.x - 1, center.y), Vector2(center.x, rect.position.y - 1),
				Vector2(raster_end.x, center.y), Vector2(center.x, raster_end.y)]:
			require(scene.map_pointer(point).xz == null, "excluded pixel " + str(point))

		scene._set_focus(true)
		var before: int = scene.accepted_clicks
		click(scene, center)
		require(scene.accepted_clicks == before + 1, "valid click")
		var retained = scene.last_valid_xz
		var outside := rect.position - Vector2.ONE
		var motion := InputEventMouseMotion.new()
		motion.position = outside
		scene._input(motion)
		click(scene, outside)
		require(scene.last_valid_xz == retained and scene.accepted_clicks == before + 1, "bar input")
		scene._set_focus(false)
		click(scene, last_pixel)
		require(scene.last_valid_xz == retained and scene.accepted_clicks == before + 1, "focus loss")
		scene._set_focus(true)
		click(scene, last_pixel)
		require(scene.accepted_clicks == before + 2 and scene.last_valid_xz != retained, "focus return")
		samples.append({"client": [client.x, client.y],
			"content_rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
			"center_xz": retained, "max_round_trip_error_px": largest_error})

	print("P2B_DISPLAY ", JSON.stringify({"method": "headless layout and synthetic input", "samples": samples, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func click(scene: Node, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = point
	scene._input(event)
