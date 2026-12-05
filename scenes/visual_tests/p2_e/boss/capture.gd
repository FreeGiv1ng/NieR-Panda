extends SceneTree

# Native XL framebuffer and pixel-centre rays through the imported opaque geometry.
const INSPECTION := "res://scenes/visual_tests/p2_e/boss/inspection.tscn"
const FPS := 60
const MOVIE_FRAMES := 204
var view
var stage: SubViewport
var camera: Camera3D
var out: String
var failures: Array[String] = []
var measure := {}
var solid: TriangleMesh


func _initialize() -> void:
	run.call_deferred()


func frame() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return stage.get_texture().get_image()


func save_image(name_string: String, img: Image) -> void:
	if img.save_png(out.path_join(name_string + ".png")) != OK:
		failures.append("write " + name_string)


func meshes(node: Node3D) -> Array:
	var result := []
	if node is MeshInstance3D:
		result.append(node)
	for child in node.find_children("*", "MeshInstance3D", true, false):
		if child.is_visible_in_tree() and child.mesh != null:
			result.append(child)
	return result


func faces(parts: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for part: MeshInstance3D in parts:
		points.append_array(part.global_transform * part.mesh.get_faces())
	return points


func surface(points: PackedVector3Array) -> TriangleMesh:
	var triangles := TriangleMesh.new()
	if points.is_empty() or not triangles.create_from_faces(points):
		failures.append("missing triangles")
	return triangles


func rect(points: PackedVector3Array) -> Rect2:
	var bounds := Rect2(camera.unproject_position(points[0]), Vector2.ZERO)
	for vertex in points:
		bounds = bounds.expand(camera.unproject_position(vertex))
	return bounds


func rect_array(box: Rect2) -> Array:
	return [snappedf(box.position.x, 0.01), snappedf(box.position.y, 0.01),
			snappedf(box.size.x, 0.01), snappedf(box.size.y, 0.01)]


func visibility(parts: Array, on_surface: bool = false) -> Dictionary:
	var points := faces(parts)
	var target := surface(points)
	var box := rect(points)
	var eye := camera.global_position
	var seen := 0
	var total := 0
	for y in range(floori(box.position.y), ceili(box.end.y)):
		for x in range(floori(box.position.x), ceili(box.end.x)):
			var ray := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5))
			var hit := target.intersect_ray(eye, ray)
			if hit.is_empty():
				continue
			total += 1
			var outer := solid.intersect_ray(eye, ray)
			if outer.is_empty():
				if not on_surface:
					seen += 1
			elif eye.distance_to(hit.position) <= eye.distance_to(outer.position) + 0.0001:
				seen += 1
	return {"xywh_px": rect_array(box), "projected_px": total, "boss_clear_px": seen}


func measure_components() -> void:
	var components := {}
	for part: MeshInstance3D in meshes(view.boss):
		components[str(part.name)] = visibility([part], true)
	measure["components"] = components
	measure["envelope_xywh_px"] = rect_array(rect(faces(meshes(view.boss))))


func gather_stills() -> void:
	view.select_state(0)
	view.select_view(0)
	view.select_sample(0)
	camera = stage.get_camera_3d()
	solid = surface(faces(meshes(view.boss)))
	measure_components()
	save_image("xl", await frame())
	var close_boxes := []
	for angle in range(1, 4):
		view.select_view(angle)
		close_boxes.append(rect_array(rect(faces(meshes(view.boss)))))
		save_image("model-%d" % angle, await frame())
	measure["inspection_view_xywh_px"] = close_boxes
	view.select_view(0)
	view.set_lineup(true)
	save_image("scale", await frame())
	camera = stage.get_camera_3d()
	var scale_boxes := {}
	var names := ["Boss", "CLEANER", "Enemy", "Player", "Y", "N"]
	var actors := [view.boss, view.cleaner, view.compare_sphere] + Array(view.rounds)
	for i in actors.size():
		var parts := meshes(actors[i]) if i < 3 else [actors[i].get_node("Body")]
		scale_boxes[names[i]] = rect_array(rect(faces(parts)))
	measure["lineup_xywh_px"] = scale_boxes
	view.set_lineup(false)
	for state in 5:
		view.select_state(state)
		view.sample_effects(0.45)
		save_image("state-%d" % state, await frame())
		if state == 2:
			view.transfer.hide()
			save_image("state-2-no-transfer", await frame())
			view.transfer.show()
	view.select_state(0)
	var positions := []
	for index in view.SAMPLES.size():
		view.select_sample(index)
		save_image("position-%d" % index, await frame())
		var point: Vector3 = view.cleaner.global_position
		positions.append({"sample": index, "cleaner_xyz": [point.x, point.y, point.z],
				"body": visibility(meshes(view.cleaner))})
	measure["cleaner_positions"] = positions
	view.set_guides(true)
	save_image("guides", await frame())
	view.set_guides(false)
	view.select_sample(2)
	for state in [2, 4]:
		view.select_state(state)
		view.sample_effects(0.30)
		save_image("traffic-%d" % state, await frame())
	view.select_state(0)
	view.select_sample(0)


func gather_transfer() -> void:
	view.select_state(2)
	for tick in 96:
		view.sample_effects(tick / float(FPS))
		var img := await frame()
		save_image("transfer/%03d" % tick, img.get_region(Rect2i(624, 260, 440, 224)))
	view.select_state(0)


func gather_rear() -> void:
	# Keep the accepted camera and real model fixed. Compare envelopes analytically,
	# and record two images of the same player position to reveal a fully hidden body.
	var all_parts := solid
	var core_only := surface(faces([view.boss.find_child("Core", true, false)]))
	var sweep := []
	for x in [0.0, 1.0, 1.7, 2.4]:
		for depth in [view.rear_tangent, 2.8, 3.0, 3.3, 3.5, 3.7, 4.0, 4.4, 4.8]:
			view.cleaner.position = view.boss.position + Vector3(x, 0.0, -depth)
			var parts := meshes(view.cleaner)
			solid = all_parts
			var row := visibility(parts)
			solid = core_only
			row["core_only_clear_px"] = visibility(parts).boss_clear_px
			row["x"] = x
			row["rear_z_offset"] = depth
			sweep.append(row)
			if x == 0.0 and (is_equal_approx(depth, view.rear_tangent) or depth in [3.3, 3.7, 4.4]):
				var label := "rear-%03d" % roundi(depth * 100)
				save_image(label, await frame())
				view.boss.hide()
				save_image(label + "-control", await frame())
				view.boss.show()
	solid = all_parts
	measure["rear_sweep"] = sweep
	view.select_sample(0)


func gather_size_control() -> void:
	# Off-line paired control. Only the Model child changes in this disposable scene.
	# All fixtures, the movement reference, floor origin and camera keep their transforms.
	var model: Node3D = view.boss.get_node("Model")
	var baseline := model.transform
	var rows := []
	for percent in [100, 90]:
		model.transform = baseline.scaled_local(Vector3.ONE * (percent / 100.0))
		solid = surface(faces(meshes(model)))
		for depth in [view.rear_tangent, 2.8, 3.3, 3.7, 4.0]:
			view.cleaner.position = view.boss.position + Vector3.FORWARD * depth
			var row := visibility(meshes(view.cleaner))
			row["model_percent"] = percent
			row["centre_distance"] = depth
			rows.append(row)
			if is_equal_approx(depth, view.rear_tangent) or depth == 3.3:
				save_image("size-%d-%d" % [percent, roundi(depth * 100)], await frame())
	model.transform = baseline
	solid = surface(faces(meshes(view.boss)))
	measure["size_control"] = rows
	view.select_sample(0)


func gather_scan() -> void:
	view.start_scan(0)
	var counts := []
	for tick in MOVIE_FRAMES:
		view.sample_scan(tick / float(FPS))
		var img := await frame()
		save_image("frames/%03d" % tick, img)
		var rounds := 0
		for shot in view.scan.shots:
			if shot.visible:
				rounds += 1
		counts.append(rounds)
		if tick in [15, 60, 103, 132]:
			save_image("b05-%03d" % tick, img)
	measure["b05_visible_shot_counts"] = counts
	view.stop_scan()
	for direction_index in [1, 2]:
		view.start_scan(direction_index)
		view.sample_scan(0.30)
		view.sample_scan(1.0)
		save_image("lock-%d" % direction_index, await frame())
		view.stop_scan()


func gather_probe() -> void:
	view.start_probe()
	var rows := []
	# Capture sample snapshots as bodies traverse the rear of the opaque model.
	for tick in range(0, roundi(view.PROBE_LENGTH * FPS), 3):
		view.sample_probe(tick / float(FPS))
		var probes := []
		for shot in view.rounds:
			if not shot.is_visible_in_tree():
				probes.append({"submitted": false})
				continue
			var col := visibility([shot.get_node("Body")])
			col["submitted"] = true
			var p: Vector3 = shot.global_position
			col["xyz"] = [p.x, p.y, p.z]
			probes.append(col)
		rows.append({"tick": tick, "bodies": probes})
		save_image("probe/%03d" % tick, await frame())
	measure["probe"] = rows
	view.stop_probe()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path() or DisplayServer.get_name() == "headless":
		push_error("Use a graphics device and -- <empty absolute capture directory>")
		quit(1)
		return
	out = args[0]
	if DirAccess.dir_exists_absolute(out):
		push_error("Use a new capture directory")
		quit(1)
		return
	for folder in ["frames", "probe", "transfer"]:
		if DirAccess.make_dir_recursive_absolute(out.path_join(folder)) != OK:
			push_error("Cannot create capture directory")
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
	for i in 8:
		await RenderingServer.frame_post_draw
	await gather_stills()
	await gather_rear()
	await gather_size_control()
	await gather_transfer()
	await gather_scan()
	await gather_probe()
	measure.merge({"viewport": [stage.size.x, stage.size.y], "fps": FPS, "movie_frames": MOVIE_FRAMES,
			"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
			"driver": RenderingServer.get_current_rendering_driver_name(), "device": RenderingServer.get_video_adapter_name(),
			"msaa_3d_enum": stage.msaa_3d, "failures": failures})
	var file := FileAccess.open(out.path_join("raster.json"), FileAccess.WRITE)
	if file:
		file.store_line(JSON.stringify(measure, "\t"))
		file.close()
	else:
		failures.append("write raster.json")
	print("P2E2_RENDER frames=", MOVIE_FRAMES, " errors=", failures)
	quit(0 if failures.is_empty() else 1)
