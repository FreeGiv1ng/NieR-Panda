extends SceneTree

const MASK := preload("res://assets/effects/p2_d/grid_mask.gd")
const FRAGMENTS := preload("res://assets/effects/p2_d/fragments.gd")
const MODEL := preload("res://assets/models/p2_c/block_shield.tscn")
var failures: Array[String] = []
var report := {}


func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures.append(label)


func run() -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i(224, 224)
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var rig := Node3D.new()
	stage.add_child(rig)
	var model := MODEL.instantiate() as Node3D
	rig.add_child(model)
	var camera := Camera3D.new()
	rig.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.8
	camera.position = Vector3(0.55, 2.0, 1.7)
	camera.look_at(Vector3(0, 0.30, 0))
	var peer := MODEL.instantiate() as Node3D
	rig.add_child(peer)
	peer.position.x = -4.0
	var peer_tip := peer.find_child("PyramidFront", true, false) as MeshInstance3D
	var tip := model.find_child("PyramidFront", true, false) as MeshInstance3D
	var accepted_material := tip.material_override
	var mask := MASK.new()
	for space: String in ["local", "world"]:
		rig.transform = Transform3D.IDENTITY
		mask.bind(model, space == "world")
		mask.set_progress(0.5)
		verify(tip.material_override != accepted_material and peer_tip.material_override == accepted_material,
				"Mask changed another model's original material")
		var before := await occupancy(stage)
		rig.position = Vector3(0.39, 0.19, -0.33)
		rig.rotation.y = 0.73
		var after := await occupancy(stage)
		var changed := 0
		for i in before.size():
			if before[i] != after[i]:
				changed += 1
		var covered := before.count(1)
		verify(covered > 3000, space + " mask has no usable silhouette")
		if space == "local":
			verify(changed < 80, "Rigid transform changed part-local mask coverage")
		else:
			verify(changed > 600, "Moving through world lattice did not change occupied cells")
		report[space] = {"covered_before": covered, "changed_pixels": changed}
		mask.set_progress(1.0)
		verify((await occupancy(stage)).count(1) == 0, "Complete mask left pixels")
		mask.restore()
		verify(tip.material_override == accepted_material and tip.visible, "Original shield not restored")

	var counts := {}
	for kind: StringName in [&"dissolve", &"extract", &"reconstruct", &"transfer"]:
		var fragments := FRAGMENTS.new()
		rig.add_child(fragments)
		fragments.configure(kind, 16, Color.DARK_GRAY, Color.WHITE, 0.07, 0.4, 1247)
		var start := Vector3(2, 0.42, -1)
		var finish := Vector3(-1, 0.5, 0)
		fragments.sample(0.45, start, finish)
		verify(fragments.global_position.is_equal_approx(start), "World position of batch")
		var submitted := fragments.multimesh.visible_instance_count
		verify(submitted > 0 and submitted <= 16, "Unexpected submitted count")
		counts[kind] = submitted
		var sample_before := fragments.multimesh.get_instance_transform(0)
		fragments.sample(1, start, finish)
		verify(not fragments.visible and fragments.multimesh.visible_instance_count == 0, "Endpoint left chips")
		fragments.sample(0.45, start, finish)
		verify(sample_before.is_equal_approx(fragments.multimesh.get_instance_transform(0)),
				"Repeated seek changed trajectory")
		fragments.free()
	stage.free()
	report["submitted_at_45_percent_of_16"] = counts
	report["viewport"] = "224x224 orthographic, co-moving camera and model, alpha threshold 0.5"
	report["engine"] = Engine.get_version_info().string
	report["renderer"] = RenderingServer.get_current_rendering_method()
	report["device"] = RenderingServer.get_video_adapter_name()
	report["failures"] = failures
	var args := OS.get_cmdline_user_args()
	if args.size() == 1:
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if file == null:
			verify(false, "Cannot write report")
		else:
			file.store_string(JSON.stringify(report, "  ") + "\n")
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)


func occupancy(stage: SubViewport) -> PackedByteArray:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var raster := stage.get_texture().get_image()
	var result := PackedByteArray()
	result.resize(raster.get_width() * raster.get_height())
	for y in raster.get_height():
		for x in raster.get_width():
			result[y * raster.get_width() + x] = int(raster.get_pixel(x, y).a > 0.5)
	return result
