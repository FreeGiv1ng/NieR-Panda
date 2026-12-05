extends SceneTree

# Raster centres against BVHs built from the exact runtime triangles. The room
# stays closed throughout; the baseline image contains the room without actors.
var view: SubViewport
var camera: Camera3D
var controls: Node
var wall_mesh := TriangleMesh.new()
var background: Image
var out_dir := ""
var rows: Array = []
var failures: Array[String] = []
const DISTANCES := [0.55, 0.43, 0.26, 0.20, 0.14, 0.11, 0.0]
var samples_sheet := Image.create_empty(DISTANCES.size() * 100, 4 * 88, false, Image.FORMAT_RGB8)
var motion_sheet := Image.create_empty(6 * 100, 4 * 88, false, Image.FORMAT_RGB8)


func _initialize() -> void:
	run.call_deferred()


func draw_frame() -> Image:
	# Wait through a full update before reading the actual SubViewport.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func build_mesh(nodes: Array) -> TriangleMesh:
	var faces := PackedVector3Array()
	for node: MeshInstance3D in nodes:
		if node.is_visible_in_tree() and node.mesh:
			faces.append_array(node.global_transform * node.mesh.get_faces())
	var mesh := TriangleMesh.new()
	if not mesh.create_from_faces(faces):
		failures.append("empty triangle mesh")
	return mesh


func save_image(frame: Image, name: String) -> void:
	if frame.save_png(out_dir.path_join(name)) != OK:
		failures.append("write " + name)


func measure(actor_index: int, region: String, kind: String, frame: Image, seconds := -1.0) -> Dictionary:
	var actor: Node3D = controls.actors[actor_index]
	# Projectile measurements cover only Body. Trail and glow contribute to the
	# rendered colour, while the unchanged body defines geometric visibility.
	var parts := actor.find_children("*", "MeshInstance3D", true, false)
	if actor_index != 0:
		parts = [actor.get_node("Body")]
	var mesh := build_mesh(parts)
	var faces := mesh.get_faces()
	var bounds := AABB(faces[0], Vector3.ZERO)
	var box := Rect2(camera.unproject_position(faces[0]), Vector2.ZERO)
	for v in faces:
		bounds = bounds.expand(v)
		box = box.expand(camera.unproject_position(v))
	var body_pixels := 0
	var visible_pixels := 0
	var contrast_pixels := 0
	var eye := camera.global_position
	for y in range(floori(box.position.y), ceili(box.end.y)):
		for x in range(floori(box.position.x), ceili(box.end.x)):
			var pixel := Vector2i(x, y)
			var ray := camera.project_ray_normal(Vector2(pixel) + Vector2(0.5, 0.5))
			var hit := mesh.intersect_ray(eye, ray)
			if hit.is_empty():
				continue
			body_pixels += 1
			if not wall_mesh.intersect_segment(eye, hit.position).is_empty():
				continue
			visible_pixels += 1
			var actual := frame.get_pixelv(pixel)
			var empty := background.get_pixelv(pixel)
			if maxf(absf(actual.r - empty.r), maxf(absf(actual.g - empty.g), absf(actual.b - empty.b))) >= 24.0 / 255.0:
				contrast_pixels += 1
	var top_present := 0
	var top_wall_clear := 0
	for x in 9:
		for z in 9:
			var top_origin := bounds.position + Vector3(bounds.size.x * (x + 0.5) / 9.0,
					bounds.size.y + 0.1, bounds.size.z * (z + 0.5) / 9.0)
			var hit := mesh.intersect_ray(top_origin, Vector3.DOWN)
			if not hit.is_empty():
				top_present += 1
				if wall_mesh.intersect_segment(eye, hit.position).is_empty():
					top_wall_clear += 1
	var position := actor.position
	var distance := minf(10.5 - absf(position.x), 8.5 - absf(position.z))
	var row := {
		"asset": controls.LABELS[actor_index], "region": region, "case": kind,
		"root_xyz": [snappedf(position.x, 0.0001), snappedf(position.y, 0.0001), snappedf(position.z, 0.0001)],
		"yaw_deg": roundi(actor.rotation_degrees.y), "centre_wall_gap": snappedf(distance, 0.0001),
		"body_y_min_max": [snappedf(bounds.position.y, 0.0001), snappedf(bounds.end.y, 0.0001)],
		"projected_body_pixels": body_pixels, "wall_clear_pixels": visible_pixels, "contrast_pixels_24": contrast_pixels,
		"vertical_top_hits": top_present, "top_wall_clear": top_wall_clear
	}
	if seconds >= 0:
		row["t_seconds"] = snappedf(seconds, 0.000001)
	if body_pixels == 0 or top_present == 0:
		failures.append("no body samples: " + str(row))
	rows.append(row)
	return row


func crop_into(sheet: Image, frame: Image, actor: Node3D, col: int, row: int) -> void:
	var point := camera.unproject_position(actor.position)
	var crop := frame.get_region(Rect2i(Vector2i(point.round()) - Vector2i(50, 44), Vector2i(100, 88)))
	crop.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(col * 100, row * 88))


func capture_motion_cycle() -> void:
	# Fixed native-pixel crop of two hazards crossing the closed near doorway.
	# The shared path has a 2.4 s period at 5 cells/s. Keep one clear cell
	# between the two visible spheres throughout, including at the turnaround.
	var folder := out_dir.path_join("motion_frames")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		failures.append("motion frame directory")
		return
	for tick in 72:
		var orange: Node3D = controls.place_motion(2, 0, tick / 30.0)
		var purple: Node3D = controls.place_motion(3, 0, tick / 30.0)
		orange.show()
		orange.position.x -= 0.7
		purple.position.x += 0.7
		var frame := await draw_frame()
		var crop := frame.get_region(Rect2i(738, 782, 444, 120))
		if crop.save_png(folder.path_join("%02d.png" % tick)) != OK:
			failures.append("motion frame " + str(tick))


func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wall-out="):
			out_dir = arg.trim_prefix("--wall-out=")
	if out_dir.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Requires a graphics device and -- --wall-out=<new directory>")
		quit(1)
		return
	if FileAccess.file_exists(out_dir.path_join("samples.json")):
		push_error("Choose a fresh result directory")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(out_dir) != OK:
		push_error("Cannot create result directory")
		quit(1)
		return
	var scene := load("res://scenes/visual_tests/p2_c/wall.tscn").instantiate() as Control
	root.add_child(scene)
	await process_frame
	controls = scene.get_node("WallTest")
	if controls.actors.size() != 4:
		push_error("Expected four actual assets")
		quit(1)
		return
	view = scene.get_node("Stage")
	camera = view.get_camera_3d()
	var room := view.get_node("Room")
	var blockers := room.get_node("Walls").get_children() + room.get_node("Gates").get_children()
	wall_mesh = build_mesh(blockers)
	if blockers.size() != 80 or not is_equal_approx(camera.rotation_degrees.x, -68.0) or not is_equal_approx(camera.fov, 34.5) or view.size != Vector2i(1920, 1080) or view.msaa_3d != Viewport.MSAA_4X:
		failures.append("unexpected M room configuration")
	# A fixed cursor outside all measured silhouettes makes before/after repeatable.
	scene.set_process_input(false)
	scene.hud.set_reticle(Vector2(820, 480))
	for actor: Node3D in controls.actors:
		actor.hide()
	for i in 32:
		await RenderingServer.frame_post_draw
	background = await draw_frame()
	controls.show_overview(0.55)
	save_image(await draw_frame(), "near-055.png")
	controls.show_overview(0.14)
	save_image(await draw_frame(), "near-014.png")
	for i in controls.actors.size():
		controls.actors[i].position.z = -8.5 + float(controls.INSET[i])
	save_image(await draw_frame(), "far-contact.png")
	for index in controls.actors.size():
		var inset: float = controls.INSET[index]
		for region: String in controls.REGIONS:
			controls.place_one(index, controls.spot(region, inset), 0.0)
			measure(index, region, "historical_or_body_reference", await draw_frame())
		# Body contact depends on orientation. Separate shared distance sweeps from
		# the historical/player reference rather than prescribing legal contacts.
		for gap: float in DISTANCES:
			for yaw: float in [0.0, 45.0, 90.0, 180.0]:
				var actor: Node3D = controls.place_one(index, controls.spot("near", gap), yaw)
				var frame := await draw_frame()
				measure(index, "near", "distance_yaw_sweep", frame)
				if yaw == 0.0:
					var col := DISTANCES.find(gap)
					crop_into(samples_sheet, frame, actor, col, index)
		for path in 2:
			# Six reproducible snapshots of the same real-time path as W in the viewer.
			var length := 6.0 if path == 0 else 1.0 - inset
			var fractions := [0.0, 0.33, 0.67, 1.0, 1.33, 1.67]
			for col in fractions.size():
				var seconds: float = fractions[col] * length / controls.SPEED[index]
				var actor: Node3D = controls.place_motion(index, path, seconds)
				var frame := await draw_frame()
				measure(index, "parallel_gate" if path == 0 else "approach_depart", "path_sample", frame, seconds)
				if path == 1:
					crop_into(motion_sheet, frame, actor, col, index)
	save_image(samples_sheet, "distance-crops.png")
	save_image(motion_sheet, "motion-crops.png")
	if "--wall-motion-frames" in OS.get_cmdline_user_args():
		await capture_motion_cycle()
	if rows.size() != 204:
		failures.append("incomplete sample matrix")
	var report := {"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "device": RenderingServer.get_video_adapter_name(),
		"engine": Engine.get_version_info().string, "closed_cells": blockers.size(),
		"width_px": view.size.x, "height_px": view.size.y, "msaa": 4, "rows": rows, "failures": failures}
	var output := FileAccess.open(out_dir.path_join("samples.json"), FileAccess.WRITE)
	if not output:
		quit(1)
		return
	output.store_line(JSON.stringify(report, "\t"))
	output.close()
	print("P2C wall: ", rows.size(), " measurements, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
