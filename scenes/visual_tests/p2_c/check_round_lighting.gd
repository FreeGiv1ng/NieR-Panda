extends SceneTree
## 仅对运行中的独立诊断实例换光和材质。所有帧使用 M 房正式相机。

const ROOM := preload("res://scenes/visual_tests/p2_b/inspection.tscn")
const SHOTS := [preload("res://assets/projectiles/p2_c/player.tscn"),
	preload("res://assets/projectiles/p2_c/y.tscn"), preload("res://assets/projectiles/p2_c/n.tscn")]
const NAMES := ["player", "y", "n"]
const TILE := Vector2i(104, 84)

var stage: SubViewport
var key: DirectionalLight3D
var key_rotation: Vector3
var west_walls: Array[MeshInstance3D] = []
var shots: Array[Node3D] = []
var centers: Array[Vector2i] = []
var failures: Array[String] = []
var output: String


func _initialize() -> void:
	run.call_deferred()


func capture() -> Image:
	for i in 8:
		await RenderingServer.frame_post_draw
	return stage.get_texture().get_image()


func save(frame: Image, filename: String) -> void:
	if frame.save_png(output.path_join(filename)) != OK:
		failures.append("write " + filename)


func configure_light(state: int) -> void:
	key.rotation_degrees = key_rotation
	if state == 2:
		key.rotation_degrees.y += 180.0
	for wall in west_walls:
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if state == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func capture_states() -> Array[Image]:
	var frames: Array[Image] = []
	for state in 3:
		configure_light(state)
		frames.append(await capture())
	configure_light(0)
	return frames


func crops(frames: Array[Image], filename: String) -> void:
	var sheet := Image.create_empty(TILE.x * 3, TILE.y * frames.size(), false, Image.FORMAT_RGB8)
	for row in frames.size():
		for col in centers.size():
			var tile := frames[row].get_region(Rect2i(centers[col] - TILE / 2, TILE))
			tile.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(tile, Rect2i(Vector2i.ZERO, TILE), Vector2i(col, row) * TILE)
	save(sheet, filename)


func is_marker(color: Color) -> bool:
	return color.r8 >= 254 and color.g8 <= 1 and color.b8 >= 254


func interior(mask: Image, center: Vector2i) -> Array[Vector2i]:
	# 完整主体通过真实深度测试。再内缩一像素，排除 4× MSAA 的混合边缘。
	var points: Array[Vector2i] = []
	for y in range(center.y - 24, center.y + 25):
		for x in range(center.x - 24, center.x + 25):
			var full := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if not is_marker(mask.get_pixel(x + dx, y + dy)):
						full = false
			if full:
				points.append(Vector2i(x, y))
	return points


func differences(a: Image, b: Image, points: Array[Vector2i]) -> Dictionary:
	var deltas: Array[int] = []
	var rgb_min := [255, 255, 255]
	var rgb_max := [0, 0, 0]
	var changed8 := 0
	for point in points:
		var c := a.get_pixelv(point)
		var d := b.get_pixelv(point)
		var delta := maxi(absi(c.r8 - d.r8), maxi(absi(c.g8 - d.g8), absi(c.b8 - d.b8)))
		deltas.append(delta)
		if delta >= 8:
			changed8 += 1
		var rgb := [c.r8, c.g8, c.b8]
		for channel in 3:
			rgb_min[channel] = mini(rgb_min[channel], rgb[channel])
			rgb_max[channel] = maxi(rgb_max[channel], rgb[channel])
	deltas.sort()
	return {"samples": points.size(), "equal": deltas.count(0), "delta_at_least_8": changed8,
		"median_max_channel_delta": deltas[deltas.size() / 2], "max_channel_delta": deltas.back(),
		"original_rgb_min": rgb_min, "original_rgb_max": rgb_max}


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		push_error("Requires a graphics device and an output folder after --")
		quit(1)
		return
	output = args[0]
	if FileAccess.file_exists(output.path_join("samples.json")) or DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Choose a fresh output folder")
		quit(1)
		return
	var scene := ROOM.instantiate()
	root.add_child(scene)
	await process_frame
	stage = scene.get_node("Stage")
	var room := stage.get_node("Room") as Node3D
	var camera := stage.get_camera_3d()
	key = room.get_node("Key")
	key_rotation = key.rotation_degrees
	scene.set_process_input(false)
	scene.hud.set_reticle(Vector2(960, 540))
	if stage.size != Vector2i(1920, 1080) or stage.msaa_3d != Viewport.MSAA_4X or not is_equal_approx(camera.rotation_degrees.x, -68.0) or not is_equal_approx(camera.fov, 34.5):
		failures.append("M room raster or camera differs")
	for wall in room.get_node("Walls").get_children():
		if is_equal_approx(wall.position.x, -11.0):
			west_walls.append(wall)
	if west_walls.size() != 19:
		failures.append("west wall count")
	for i in SHOTS.size():
		var shot := SHOTS[i].instantiate() as Node3D
		room.add_child(shot)
		# Historical light-control centre, inside the measured wall shadow.
		# The enlarged enemy sphere overlaps the wall in this diagnostic.
		var inset := 0.12 if i == 0 else 0.21
		shot.position = Vector3(-10.5 + inset, 0.58, -2.0 + i * 2.0)
		shots.append(shot)
		centers.append(Vector2i(camera.unproject_position(shot.global_position).round()))

	var actual := await capture_states()
	crops(actual, "shadow-crops.png")
	save(actual[0], "room.png")
	var gray := StandardMaterial3D.new()
	gray.albedo_color = Color(0.5, 0.5, 0.5)
	gray.roughness = 0.8
	gray.metallic_specular = 0.0
	for shot in shots:
		for part: MeshInstance3D in shot.find_children("*", "MeshInstance3D", true, false):
			part.visible = part.name == &"Body"
		shot.get_node("Body").material_override = gray
	var controls := await capture_states()
	crops(controls, "lit-control-crops.png")

	var marker := StandardMaterial3D.new()
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.albedo_color = Color.MAGENTA
	for shot in shots:
		shot.get_node("Body").material_override = marker
	var mask := await capture()
	for shot in shots:
		shot.hide()
	configure_light(0)
	var empty_shadow := await capture()
	configure_light(1)
	var empty_clear := await capture()
	var stats := {}
	for i in shots.size():
		var points := interior(mask, centers[i])
		if points.is_empty():
			failures.append(NAMES[i] + " empty interior mask")
			continue
		var item := {}
		item["empty_background_shadow_change_under_silhouette"] = differences(empty_shadow, empty_clear, points)
		for state in [1, 2]:
			var name_for_state := "wall_cast_disabled" if state == 1 else "key_yaw_plus_180"
			var probe := differences(controls[0], controls[state], points)
			var body := differences(actual[0], actual[state], points)
			if body.max_channel_delta > 1:
				failures.append(NAMES[i] + "/" + name_for_state + " energy brightness varies")
			if probe.delta_at_least_8 < 5:
				failures.append(NAMES[i] + "/" + name_for_state + " insufficient lit control response")
			item[name_for_state] = {"actual": body, "lit_control": probe}
		var p := shots[i].position
		item["position"] = [p.x, p.y, p.z]
		stats[NAMES[i]] = item
	var data := {"adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "stage_size": [stage.size.x, stage.size.y],
		"key_degrees": [key_rotation.x, key_rotation.y, key_rotation.z], "west_wall_count": west_walls.size(),
		"shots": stats, "failures": failures}
	var file := FileAccess.open(output.path_join("samples.json"), FileAccess.WRITE)
	if file:
		file.store_line(JSON.stringify(data, "\t"))
		file.close()
	else:
		failures.append("write report")
	print("P2-C-R2 lighting ", failures)
	quit(0 if failures.is_empty() else 1)
