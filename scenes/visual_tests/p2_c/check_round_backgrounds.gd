extends SceneTree
## P2-C-R1：原机位、原高度，按真实网格区分弹体背后的墙、地面和敌人。

const BASE := preload("res://scenes/visual_tests/p2_b/inspection.tscn")
const BLOCK := preload("res://assets/models/p2_c/block_black.tscn")
const SHOTS := [
	preload("res://assets/projectiles/p2_c/player.tscn"),
	preload("res://assets/projectiles/p2_c/y.tscn"),
	preload("res://assets/projectiles/p2_c/n.tscn")
]
const LABELS := ["player", "y", "n"]
const ROWS := ["far_wall", "floor", "black_block"]
const SHOT_X := [-4.0, -2.0, 2.5]
const BLOCK_Z := -5.25
const CROP := Vector2i(100, 76)
var stage: SubViewport
var camera: Camera3D
var walls: TriangleMesh
var enemies: TriangleMesh
var destination := ""
var shots: Array[Node3D] = []
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func world_mesh(instances: Array) -> TriangleMesh:
	var faces := PackedVector3Array()
	for instance: MeshInstance3D in instances:
		faces.append_array(instance.global_transform * instance.mesh.get_faces())
	var result := TriangleMesh.new()
	if not result.create_from_faces(faces):
		failures.append("empty triangle mesh")
	return result


func draw_frame() -> Image:
	for i in 5:
		await RenderingServer.frame_post_draw
	return stage.get_texture().get_image()


func write_image(frame: Image, filename: String) -> void:
	if frame.save_png(destination.path_join(filename)) != OK:
		failures.append("save " + filename)


func measure(shot: Node3D, expected: String, crop: Rect2i, empty: Image, frame: Image) -> Dictionary:
	var body := world_mesh([shot.get_node("Body")])
	var projected := 0
	var backed := 0
	var different := 0
	var occluded := 0
	var deltas: Array[float] = []
	var gray: Array[float] = []
	for y in range(crop.position.y, crop.end.y):
		for x in range(crop.position.x, crop.end.x):
			var pixel := Vector2i(x, y)
			var eye := camera.global_position
			var ray := camera.project_ray_normal(Vector2(pixel) + Vector2(0.5, 0.5))
			var hit := body.intersect_ray(eye, ray)
			if hit.is_empty():
				continue
			projected += 1
			var floor_point: Vector3 = Plane(Vector3.UP, 0.0).intersects_ray(eye, ray)
			var wall := walls.intersect_segment(eye, floor_point)
			var enemy := enemies.intersect_segment(eye, floor_point)
			var first_distance := eye.distance_squared_to(floor_point)
			var surface := "floor"
			if not wall.is_empty():
				first_distance = eye.distance_squared_to(wall.position)
				surface = "far_wall"
			if not enemy.is_empty() and eye.distance_squared_to(enemy.position) < first_distance:
				first_distance = eye.distance_squared_to(enemy.position)
				surface = "black_block"
			if first_distance <= eye.distance_squared_to(hit.position):
				occluded += 1
				continue
			if surface != expected:
				continue
			backed += 1
			var a := frame.get_pixelv(pixel)
			var b := empty.get_pixelv(pixel)
			var delta := 255.0 * maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
			deltas.append(delta)
			gray.append(255.0 * (0.2126 * a.r + 0.7152 * a.g + 0.0722 * a.b))
			if roundi(delta) >= 24:
				different += 1
	if backed == 0:
		failures.append("missing backdrop " + str(shot.name) + " " + expected)
	deltas.sort()
	gray.sort()
	return {
		"root_xyz": [shot.position.x, shot.position.y, shot.position.z],
		"projected_body_pixel_centres": projected, "occluded_body_pixel_centres": occluded,
		"on_intended_background": backed, "on_background_delta_rgb_at_least_24": different,
		"on_background_median_max_channel_delta_255": roundi(deltas[backed / 2]) if backed > 0 else null,
		"on_background_median_display_gray_255": roundi(gray[backed / 2]) if backed > 0 else null
	}


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Requires graphics and a fresh output directory after --")
		quit(1)
		return
	destination = args[0]
	if FileAccess.file_exists(destination.path_join("samples.json")) or DirAccess.make_dir_recursive_absolute(destination) != OK:
		push_error("Choose a fresh output directory")
		quit(1)
		return
	var scene := BASE.instantiate()
	root.add_child(scene)
	await process_frame
	stage = scene.get_node("Stage")
	var room := stage.get_node("Room")
	camera = stage.get_camera_3d()
	if stage.size != Vector2i(1920, 1080) or stage.msaa_3d != Viewport.MSAA_4X or not is_equal_approx(camera.fov, 34.5) or not is_equal_approx(camera.rotation_degrees.x, -68):
		failures.append("M camera or viewport")
	scene.set_process_input(false)
	scene.hud.set_reticle(Vector2(1150, 490))
	walls = world_mesh(room.get_node("Walls").get_children() + room.get_node("Gates").get_children())
	var block_parts: Array = []
	for col in 3:
		var block := BLOCK.instantiate() as Node3D
		room.add_child(block)
		block.position = Vector3(SHOT_X[col], 0.0, BLOCK_Z)
		block_parts.append_array(block.find_children("*", "MeshInstance3D", true, false))
	enemies = world_mesh(block_parts)
	for row in ROWS.size():
		for col in SHOTS.size():
			var shot := SHOTS[col].instantiate() as Node3D
			room.add_child(shot)
			shot.rotation.y = -PI / 2
			var body := shot.get_node("Body") as MeshInstance3D
			var half_depth := (body.global_transform * body.mesh.get_aabb()).size.z * 0.5
			var z := 1.0
			if row == 0:
				z = -8.5 + half_depth + 0.01
			elif row == 2:
				# 黑体的后端为局部 +Z 0.625。弹壳离端面一律 0.01 格。
				z = BLOCK_Z + 0.625 + half_depth + 0.01
			shot.position = Vector3(SHOT_X[col], 0.58, z)
			shot.hide()
			shots.append(shot)
	for i in 24:
		await RenderingServer.frame_post_draw
	var empty := await draw_frame()
	for shot in shots:
		shot.show()
	var frame := await draw_frame()
	write_image(frame, "room.png")
	var sheet := Image.create_empty(CROP.x * 3, CROP.y * 3, false, Image.FORMAT_RGB8)
	var rows := {}
	for row in ROWS.size():
		var stats := {}
		for col in SHOTS.size():
			var shot := shots[row * 3 + col]
			var anchor := Vector2i(camera.unproject_position(shot.position).round())
			var crop := Rect2i(anchor - CROP / 2, CROP)
			var tile := frame.get_region(crop)
			tile.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(tile, Rect2i(Vector2i.ZERO, CROP), Vector2i(col, row) * CROP)
			stats[LABELS[col]] = measure(shot, ROWS[row], crop, empty, frame)
		rows[ROWS[row]] = stats
	write_image(sheet, "native-crops.png")
	var report := {
		"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"stage_size": [stage.size.x, stage.size.y], "pitch_degrees": camera.rotation_degrees.x,
		"fov_degrees": camera.fov, "tile_size": [CROP.x, CROP.y], "yaw_degrees": -90,
		"shots": rows, "failures": failures
	}
	var output := FileAccess.open(destination.path_join("samples.json"), FileAccess.WRITE)
	if output:
		output.store_line(JSON.stringify(report, "\t"))
		output.close()
	else:
		failures.append("write JSON")
	print("P2-C-R1 background failures: ", failures)
	quit(0 if failures.is_empty() else 1)
