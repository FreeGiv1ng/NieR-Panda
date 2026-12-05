extends SceneTree

const VIEWER := preload("res://scenes/visual_tests/p2_e/mixed.tscn")
const FPS := 60
# Fixed native crop covering all three patterns and their emitters.
const CROP := Rect2i(500, 228, 952, 552)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path() or DisplayServer.get_name() == "headless":
		push_error("Run on a graphics device with -- <fresh absolute output folder>")
		quit(1)
		return
	var out: String = args[0]
	if DirAccess.make_dir_recursive_absolute(out) != OK or not DirAccess.get_files_at(out).is_empty():
		push_error("Choose an empty output folder")
		quit(1)
		return
	var view := VIEWER.instantiate()
	root.add_child(view)
	view.playing = false
	view.set_process_input(false)
	view.hud.has_reticle = false
	view.hud.queue_redraw()
	var camera: Camera3D = view.stage.get_camera_3d()
	var samples := []
	var failures := []
	var types := []
	for round_node: Node3D in view.rounds:
		types.append(round_node.scene_file_path.get_file().get_basename())
	for tick in roundi(view.PERIOD * FPS):
		view.sample(tick / float(FPS))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame: Image = view.stage.get_texture().get_image()
		if frame.get_region(CROP).save_png(out.path_join("%03d.png" % tick)) != OK:
			failures.append("frame %d" % tick)
		if tick == 21 and frame.save_png(out.path_join("room.png")) != OK:
			failures.append("full frame")
		var xyz := []
		var px := []
		for actor: Node3D in view.rounds:
			var point := actor.global_position
			var screen := camera.unproject_position(point)
			xyz.append([point.x, point.y, point.z])
			px.append([screen.x, screen.y])
			if not CROP.has_point(Vector2i(screen)):
				failures.append("centre outside capture %d" % tick)
		var drawn: int = view.link.multimesh.visible_instance_count if view.link.visible else 0
		samples.append({"tick": tick, "world": xyz, "screen": px, "link_fragments": drawn})
		if tick == 21:
			# Verify that submitted P2-D chips actually contribute pixels to the mixed frame.
			view.link.hide()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var control: Image = view.stage.get_texture().get_image()
			if control.save_png(out.path_join("no-link.png")) != OK:
				failures.append("link control")
	var body: MeshInstance3D = view.rounds[0].get_node("Body")
	# Measure along a local diameter; a world-axis AABB of a rotated box is larger.
	var world_diameter := body.global_basis.y.length() * body.mesh.get_aabb().size.y
	var report := {"engine": Engine.get_version_info().string, "driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "device": RenderingServer.get_video_adapter_name(),
		"viewport": [view.stage.size.x, view.stage.size.y], "camera_xyz": [camera.position.x, camera.position.y, camera.position.z],
		"orb_world_diameter": world_diameter, "pitch": camera.rotation_degrees.x, "fov": camera.fov, "fps": FPS, "crop_xywh": [CROP.position.x,
			CROP.position.y, CROP.size.x, CROP.size.y], "types": types, "samples": samples, "failures": failures}
	var file := FileAccess.open(out.path_join("capture.json"), FileAccess.WRITE)
	if not file:
		failures.append("json output")
	else:
		file.store_line(JSON.stringify(report))
		file.close()
	print("P2E_MIXED frames=", samples.size(), " failures=", failures)
	quit(0 if failures.is_empty() else 1)
