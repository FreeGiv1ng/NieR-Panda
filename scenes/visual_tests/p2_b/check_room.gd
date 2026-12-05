extends SceneTree

# 独立运行，检查生产场景的实例、实际投影、画面采样和基础渲染开销。
const SCENE = "res://scenes/visual_tests/p2_b/inspection.tscn"
var failures: Array[String] = []
var results := {}


func _initialize() -> void:
	run.call_deferred()


func require(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)


func pair(v: Vector2) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001)]


func check_room(room: Node3D) -> void:
	var walls := room.get_node("Walls")
	var gates := room.get_node("Gates")
	var floor_tile := room.get_node("Floor") as MeshInstance3D
	var bounds := floor_tile.global_transform * floor_tile.get_aabb()
	require(bounds.position.is_equal_approx(Vector3(-10.5, 0, -8.5)), "floor origin")
	require(bounds.size.is_equal_approx(Vector3(21, 0, 17)), "floor extent")
	require(walls.get_child_count() == 74 and gates.get_child_count() == 6, "ring counts")
	var occupied := {}
	for group in [walls, gates]:
		for block: MeshInstance3D in group.get_children():
			var coord := Vector2i(roundi(block.position.x), roundi(block.position.z))
			var box := block.global_transform * block.get_aabb()
			require(not occupied.has(coord), "duplicate block " + str(coord))
			occupied[coord] = group
			require(box.position.is_equal_approx(Vector3(coord.x - 0.5, 0, coord.y - 0.5)), "block origin " + str(coord))
			require(box.size.is_equal_approx(Vector3.ONE), "block extent " + str(coord))
			require(block.is_visible_in_tree(), "initial ring visibility")
	for z in range(-9, 10):
		for x in range(-11, 12):
			var group = occupied.get(Vector2i(x, z))
			if absi(x) == 11 or absi(z) == 9:
				require(group == (gates if absi(x) <= 1 else walls), "ring or doorway placement")
			else:
				require(group == null, "occupied field cell")
	room.call("set_gates_open", true)
	for gate: MeshInstance3D in gates.get_children():
		require(not gate.is_visible_in_tree(), "open threshold")
	for wall: MeshInstance3D in walls.get_children():
		require(wall.is_visible_in_tree(), "open wall")
	room.call("set_gates_open", false)
	results.geometry = {"floor_cells": 357, "walls": walls.get_child_count(), "gates": gates.get_child_count(), "door_width": 3}


func check_projection(camera: Camera3D) -> void:
	require(camera.projection == Camera3D.PROJECTION_PERSPECTIVE and camera.current, "active perspective")
	require(is_equal_approx(camera.rotation_degrees.x, -68.0) and camera.position.z > 0, "camera angle")
	var corners := {}
	for z in [-8.5, 8.5]:
		for x in [-10.5, 10.5]:
			var point := Vector3(x, 0, z)
			var uv := camera.unproject_position(point)
			require(Rect2(0, 0, 1920, 1080).has_point(uv), "clipped field corner")
			var hit = Plane(Vector3.UP, 0).intersects_ray(camera.project_ray_origin(uv), camera.project_ray_normal(uv))
			require(hit != null and point.distance_to(hit) < 0.001, "floor projection round-trip")
			corners[str(point)] = pair(uv)
	# 远端与入口均量到可见实体最外缘，生命格顶边位于 Y=1006。
	var far_threshold_y := camera.unproject_position(Vector3(0, 0, -10.5)).y
	var far_wall_y := camera.unproject_position(Vector3(0, 1, -9.5)).y
	var near_plinth_y := camera.unproject_position(Vector3(0, -0.45, 10.5)).y
	var hud_gap := 1006.0 - near_plinth_y
	require(minf(far_wall_y, far_threshold_y) > 0 and hud_gap > 0, "thresholds within HUD-safe frame")
	var target: Vector3 = Plane(Vector3.UP, 0).intersects_ray(camera.position, -camera.global_basis.z)
	results.camera = {
		"position": [camera.position.x, camera.position.y, camera.position.z], "pitch_deg": camera.rotation_degrees.x,
		"distance": camera.position.distance_to(target), "target": [target.x, target.y, target.z],
		"fov_vertical_deg": camera.fov, "net_corners_px": corners,
		"far_threshold_top_y_px": far_threshold_y, "far_wall_top_y_px": far_wall_y,
		"near_plinth_bottom_y_px": near_plinth_y, "hud_gap_px": hud_gap
	}


func sample_grid(frame: Image, camera: Camera3D) -> void:
	var rows := []
	for z in [-6, 0, 6]:
		var center := camera.unproject_position(Vector3(0, 0, z))
		var edge := camera.unproject_position(Vector3(0.5, 0, z))
		var border_color := Color.WHITE
		# 细线跨像素覆盖，比较边界两侧最近的屏幕采样点。
		for x in range(floori(edge.x) - 1, ceili(edge.x) + 1):
			var c := frame.get_pixel(x, roundi(edge.y))
			if c.get_luminance() < border_color.get_luminance():
				border_color = c
		var fill := frame.get_pixelv(Vector2i(center) + Vector2i(3, 3))
		require(fill.get_luminance() > border_color.get_luminance(), "grid visible at z=" + str(z))
		rows.append({"z": z, "pitch_x_px": snappedf(2 * (edge.x - center.x), 0.01), "cell_srgb": fill.to_html(false), "boundary_srgb": border_color.to_html(false)})
	results.grid_samples = rows


func measure_probes(room: Node3D, stage: SubViewport, camera: Camera3D, normal: Image, png := "") -> Dictionary:
	room.call("set_diagnostics", true)
	for i in 8:
		await RenderingServer.frame_post_draw
	var marked := stage.get_texture().get_image()
	if not png.is_empty():
		require(marked.save_png(png) == OK, "probe screenshot")
	var tops := {}
	for probe: MeshInstance3D in room.get_node("Diagnostics").get_children():
		var box := probe.global_transform * probe.get_aabb()
		var visible_samples := 0
		for col in 9:
			for row in 9:
				var top := box.position + box.size * Vector3((col + 0.5) / 9, 1, (row + 0.5) / 9)
				var pixel := Vector2i(camera.unproject_position(top))
				# 两帧同像素对照。标记材质深于地面和白墙，排除轻微阴影漂移。
				if normal.get_pixelv(pixel).r - marked.get_pixelv(pixel).r > 0.18:
					visible_samples += 1
		tops[str(probe.name)] = visible_samples
	require(tops.get("Gauge_0_0", 0) >= 70, "center probe visibility")
	room.call("set_diagnostics", false)
	return tops


func compare_angle(room: Node3D, stage: SubViewport, camera: Camera3D, png: String) -> void:
	# 重建首轮 60°、36 镜距及垂直 FOV 32° 的已留证机位。
	camera.rotation_degrees.x = -60.0
	camera.fov = 32.0
	camera.position = Vector3(0, 31.176915, 19.9)
	for i in 8:
		await RenderingServer.frame_post_draw
	var frame := stage.get_texture().get_image()
	var tops := await measure_probes(room, stage, camera, frame, png)
	results.historical_camera_60 = {"degrees": 60, "fov_vertical_deg": 32, "visible_top_samples_out_of_81": tops}


func run() -> void:
	var pack := load(SCENE) as PackedScene
	if pack == null or DisplayServer.get_name() == "headless":
		push_error("P2-B check requires the scene and an actual graphics device")
		quit(1)
		return
	var inspection := pack.instantiate()
	root.add_child(inspection)
	await process_frame
	var stage := inspection.get_node("Stage") as SubViewport
	var room := stage.get_node("Room") as Node3D
	var camera := stage.get_camera_3d()
	require(stage.size == Vector2i(1920, 1080) and stage.msaa_3d == Viewport.MSAA_4X, "stage raster")
	require(root.size == stage.size, "use --resolution 1920x1080")
	require(RenderingServer.get_current_rendering_method() == "forward_plus", "Forward+")
	check_room(room)
	check_projection(camera)
	for i in 120:
		await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	for i in 240:
		await RenderingServer.frame_post_draw
	var frame_ms := (Time.get_ticks_usec() - start) / 240000.0
	results.baseline = {
		"frames": 240, "warmup_frames": 120, "wall_clock_ms_per_frame": snappedf(frame_ms, 0.001),
		"fps": snappedf(1000 / frame_ms, 0.01), "vsync_mode": DisplayServer.window_get_vsync_mode(),
		"device": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "engine": Engine.get_version_info().string,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"viewport": [stage.size.x, stage.size.y], "msaa": "4x"
	}
	var normal := stage.get_texture().get_image()
	sample_grid(normal, camera)
	var probes_png := ""
	var historical_png := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			var folder := arg.trim_prefix("--capture-dir=")
			require(normal.save_png(folder.path_join("room-closed.png")) == OK, "normal screenshot")
			probes_png = folder.path_join("occlusion.png")
		elif arg.begins_with("--historical-60-png="):
			historical_png = arg.trim_prefix("--historical-60-png=")
	results.visible_top_samples_out_of_81 = await measure_probes(room, stage, camera, normal, probes_png)
	if not historical_png.is_empty():
		await compare_angle(room, stage, camera, historical_png)
	results.failures = failures
	print("P2B_CHECK ", JSON.stringify(results))
	quit(0 if failures.is_empty() else 1)
