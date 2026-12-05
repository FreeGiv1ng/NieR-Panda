extends "res://scenes/visual_tests/p2_e/boss/capture.gd"

# Capture both builds with the same camera, exact world samples and ray measurement.
# "first-look" requires the preserved first-look project, including its original shader.
const FIRST_LOOK_GLB := "0216ed58c45fe4c0a689913747780731eedb06aba838eb7be63701aa37e69986"


func identity_record() -> Dictionary:
	var pose := camera.global_transform
	return {"boss_glb": FileAccess.get_sha256("res://assets/boss/panda_core.glb"),
			"critical_shader": FileAccess.get_sha256("res://assets/boss/critical_surface.gdshader"),
			"camera_xyz": [pose.origin.x, pose.origin.y, pose.origin.z],
			"pitch_yaw_roll_deg": [camera.rotation_degrees.x, camera.rotation_degrees.y, camera.rotation_degrees.z],
			"vertical_fov_deg": camera.fov, "viewport_wh": [stage.size.x, stage.size.y],
			"device": RenderingServer.get_video_adapter_name(), "renderer": RenderingServer.get_current_rendering_method()}


func sample_world_positions() -> void:
	var rows := []
	var positions := [Vector2(0, 1.99), Vector2(0, 2.49), Vector2(0, 2.80),
			Vector2(0, 3.30), Vector2(1.70, 2.80), Vector2(-3.3, 0), Vector2(3.3, 0)]
	for point: Vector2 in positions:
		view.cleaner.global_position = view.boss.global_position + Vector3(point.x, 0, -point.y)
		var row := visibility(meshes(view.cleaner))
		row["x_offset"] = point.x
		row["rear_offset"] = point.y
		rows.append(row)
		save_image("fixed-%d" % (rows.size() - 1), await frame())
	measure["same_world_positions"] = rows
	view.select_sample(0)


func gather_size_control() -> void:
	# The R1 showcase always uses the shared 3-grid body, including in these measurements.
	view.select_sample(0)
	measure["r1"] = identity_record()
	await sample_world_positions()


func gather_probe() -> void:
	# Match the measured opaque triangles; the critical pose adds a GPU vertex offset.
	view.select_state(0)
	await super.gather_probe()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[1] != "first-look":
		await super.run()
		return
	out = args[0]
	if not out.is_absolute_path() or DirAccess.dir_exists_absolute(out) or DisplayServer.get_name() == "headless":
		push_error("First-look controls need Vulkan and a new absolute output directory")
		quit(1)
		return
	if FileAccess.get_sha256("res://assets/boss/panda_core.glb") != FIRST_LOOK_GLB or DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Expected original first-look GLB and writable output")
		quit(1)
		return
	view = load(INSPECTION).instantiate()
	root.add_child(view)
	await process_frame
	view.set_process(false)
	view.set_process_input(false)
	stage = view.stage
	view.hud.has_reticle = false
	view.hud.queue_redraw()
	camera = stage.get_camera_3d()
	for i in 8:
		await RenderingServer.frame_post_draw
	measure["first_look"] = identity_record()
	solid = surface(faces(meshes(view.boss)))
	await sample_world_positions()
	var model: Node3D = view.boss.get_node("Model")
	var baseline := model.transform
	var sizes := {}
	for percent in [100, 90, 75]:
		model.transform = baseline.scaled_local(Vector3.ONE * (percent / 100.0))
		view.set_lineup(true)
		view.select_state(0)
		save_image("scale-%d" % percent, await frame())
		sizes[str(percent)] = {
			"core_xywh_px": rect_array(rect(faces([model.find_child("Core", true, false)]))),
			"envelope_xywh_px": rect_array(rect(faces(meshes(model))))
		}
		view.set_lineup(false)
		for state_index in [0, 4]:
			view.select_state(state_index)
			save_image("material-%d-%d" % [percent, state_index], await frame())
	model.transform = baseline
	measure["projected_at_percent"] = sizes
	measure["failures"] = failures
	var report := FileAccess.open(out.path_join("control.json"), FileAccess.WRITE)
	if not report:
		quit(1)
		return
	report.store_line(JSON.stringify(measure, "\t"))
	report.close()
	quit(0 if failures.is_empty() else 1)
