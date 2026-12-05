extends SceneTree

# Measure the same pixel-centre rays against runtime triangles as P2-C wall_check.
# Keep the before/after colour samples from a fixed 1920×1080 SubViewport.
const INSPECTION := preload("res://scenes/visual_tests/p2_e/inspection.tscn")
const MOTION_RECT := Rect2i(656, 324, 608, 248)
const MOTION_FPS := 60
const CROP_SIZE := Vector2i(100, 88)
const CROP_REGIONS := ["center", "near", "near_left"]
var out_dir: String
var scene
var exhibits
var stage: SubViewport
var camera: Camera3D
var wall: TriangleMesh
var background: Image
var contact_sheet: Image
var clearance: Image
var orb_contacts: Image
var motion_samples: Array[Dictionary] = []
var samples: Array[Dictionary] = []
var failures: Array[String] = []


func _initialize() -> void:
	capture.call_deferred()


func render_frame() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return stage.get_texture().get_image()


func save_image(frame: Image, filename: String) -> void:
	if frame.save_png(out_dir.path_join(filename)) != OK:
		failures.append("write " + filename)


func world_faces(parts: Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for part: MeshInstance3D in parts:
		faces.append_array(part.global_transform * part.mesh.get_faces())
	return faces


func measure(asset_index: int, region: String, frame: Image) -> void:
	var actor: Node3D = exhibits.actors[asset_index]
	var parts := actor.find_children("*", "MeshInstance3D", true, false)
	if asset_index >= exhibits.FIRST_ROUND:
		parts = [actor.get_node("Body")]
	var faces := world_faces(parts)
	var mesh := TriangleMesh.new()
	if faces.is_empty() or not mesh.create_from_faces(faces):
		failures.append("empty body " + actor.name)
		return
	var box := Rect2(camera.unproject_position(faces[0]), Vector2.ZERO)
	for vertex in faces:
		box = box.expand(camera.unproject_position(vertex))
	var pixels := 0
	var clear := 0
	var contrast := 0
	var eye := camera.global_position
	for y in range(floori(box.position.y), ceili(box.end.y)):
		for x in range(floori(box.position.x), ceili(box.end.x)):
			var ray := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5))
			var hit := mesh.intersect_ray(eye, ray)
			if hit.is_empty():
				continue
			pixels += 1
			if not wall.intersect_segment(eye, hit.position).is_empty():
				continue
			clear += 1
			var actual := frame.get_pixel(x, y)
			var empty := background.get_pixel(x, y)
			if maxf(absf(actual.r - empty.r), maxf(absf(actual.g - empty.g), absf(actual.b - empty.b))) >= 24.0 / 255.0:
				contrast += 1
	if pixels == 0:
		failures.append("no projected body pixels for " + actor.name)
	var root_px := camera.unproject_position(actor.position)
	var position := actor.position
	var dims: Vector2i = scene.Profiles.SIZES[scene.room_index]
	var wall_distance := minf(dims.x * 0.5 - absf(position.x), dims.y * 0.5 - absf(position.z))
	samples.append({
		"room": scene.Profiles.NAMES[scene.room_index], "region": region,
		"asset": exhibits.LABELS[asset_index], "yaw_deg": roundi(actor.rotation_degrees.y),
		"centre_wall_gap": snappedf(wall_distance, 0.0001), "root_xyz": [position.x, position.y, position.z],
		"root_px": [roundi(root_px.x), roundi(root_px.y)],
		"projected_width_px": snappedf(box.size.x, 0.01), "projected_height_px": snappedf(box.size.y, 0.01),
		"projected_body_pixels": pixels, "wall_clear_pixels": clear, "contrast_pixels_24": contrast
	})
	var crop_row := CROP_REGIONS.find(region)
	var source := Rect2i(Vector2i(root_px.round()) - CROP_SIZE / 2, CROP_SIZE)
	if asset_index == 0 and region == "near" and scene.yaw_step in [0, 4]:
		var row := (2 if scene.yaw_step == 4 else 0) + (1 if exhibits.cleaner_inset > 0.5 else 0)
		clearance.blit_rect(frame, source, Vector2i(scene.room_index, row) * CROP_SIZE)
	if asset_index == 0 and region == "near_left" and scene.yaw_step == 1:
		var row := 5 if exhibits.cleaner_inset > 0.6 else 4
		clearance.blit_rect(frame, source, Vector2i(scene.room_index, row) * CROP_SIZE)
	if crop_row >= 0 and scene.yaw_step == 0 and exhibits.cleaner_inset < 0.5:
		var origin := Vector2i(asset_index, scene.room_index * CROP_REGIONS.size() + crop_row) * CROP_SIZE
		# Taller S-room models extend farther above the root pixel than below.
		# Centre this comparison on the projected body so its top fits the crop.
		var body_crop := Rect2i(Vector2i(box.get_center().round()) - CROP_SIZE / 2, CROP_SIZE)
		contact_sheet.blit_rect(frame, body_crop, origin)
	# Pair the historical centre inset with a true face-tangent control.
	var orb_region := ["near", "near_tangent", "near_left", "near_left_tangent"].find(region)
	if asset_index > exhibits.FIRST_ROUND and orb_region >= 0:
		var slot := Vector2i(orb_region * 2 + asset_index - exhibits.FIRST_ROUND - 1, scene.room_index)
		orb_contacts.blit_rect(frame, source, slot * CROP_SIZE)


func capture_room(index: int) -> void:
	scene.select_room(index)
	scene.yaw_step = 0
	scene.select_layout(0)
	camera = stage.get_camera_3d()
	var name_string: String = scene.Profiles.NAMES[index]
	var room: Node = scene.room
	var blockers := room.get_node("Walls").get_children() + room.get_node("Gates").get_children()
	wall = TriangleMesh.new()
	if not wall.create_from_faces(world_faces(blockers)):
		failures.append("empty closed wall " + name_string)
		return
	exhibits.hide()
	for wait_frame in 6:
		await RenderingServer.frame_post_draw
	background = await render_frame()
	save_image(background, "empty-%s.png" % name_string)
	exhibits.show()
	save_image(await render_frame(), "overview-%s.png" % name_string)
	scene.select_layout(1)
	save_image(await render_frame(), "wall-%s.png" % name_string)
	# Nine shifts, each with distinct slots. Every asset visits each edge, corner and centre.
	for offset in exhibits.REGIONS.size():
		scene.region_offset = offset
		scene.select_layout(2)
		var frame := await render_frame()
		for i in exhibits.actors.size():
			var region: String = exhibits.REGIONS[(offset + i) % exhibits.REGIONS.size()]
			measure(i, region, frame)
	for region: String in ["near", "near_left"]:
		for i in [exhibits.FIRST_ROUND + 1, exhibits.FIRST_ROUND + 2]:
			scene.region_offset = posmod(exhibits.REGIONS.find(region) - i, exhibits.REGIONS.size())
			scene.select_layout(2)
			var orb: Node3D = exhibits.actors[i]
			var body: MeshInstance3D = orb.get_node("Body")
			var radius: float = body.mesh.radius * body.global_basis.x.length()
			var tangent: Vector2 = exhibits.region_point(region, Vector2(scene.Profiles.SIZES[index]) * 0.5, radius)
			orb.position = Vector3(tangent.x, orb.position.y, tangent.y)
			measure(i, region + "_tangent", await render_frame())
	# Rotate the original player body and white shot at the CLOSE wall, keeping
	# their P2-C root insets. These probes do not define legal gameplay contacts.
	for turn in [1, 2, 4]:
		scene.yaw_step = turn
		for i in [0, exhibits.FIRST_ROUND]:
			scene.region_offset = posmod(exhibits.REGIONS.find("near") - i, exhibits.REGIONS.size())
			scene.select_layout(2)
			measure(i, "near", await render_frame())
	exhibits.cleaner_inset = 0.55
	scene.region_offset = exhibits.REGIONS.find("near")
	for turn in [0, 4]:
		scene.yaw_step = turn
		scene.select_layout(2)
		measure(0, "near", await render_frame())
	scene.region_offset = exhibits.REGIONS.find("near_left")
	scene.yaw_step = 1
	for inset in [0.43, 0.70]:
		exhibits.cleaner_inset = inset
		scene.select_layout(2)
		measure(0, "near_left", await render_frame())
	exhibits.cleaner_inset = 0.43
	scene.yaw_step = 0
	scene.select_layout(0)
	print("P2E1_CAPTURED ", name_string, " samples=", samples.size())


func capture_motion(index: int) -> void:
	scene.select_room(index)
	scene.select_layout(3)
	scene.motion_playing = false
	camera = stage.get_camera_3d()
	var room_name: String = scene.Profiles.NAMES[index]
	var folder := "motion-" + room_name
	if DirAccess.make_dir_absolute(out_dir.path_join(folder)) != OK:
		failures.append("create " + folder)
		return
	var frame_count := roundi(exhibits.MOTION_PERIOD * MOTION_FPS)
	for frame_index in frame_count:
		exhibits.set_motion_time(frame_index / float(MOTION_FPS))
		var frame := await render_frame()
		save_image(frame.get_region(MOTION_RECT), "%s/%03d.png" % [folder, frame_index])
		var centers := []
		for i in range(exhibits.FIRST_ROUND, exhibits.actors.size()):
			var position: Vector3 = exhibits.actors[i].position
			var pixel := camera.unproject_position(position)
			centers.append({"xyz": [position.x, position.y, position.z], "px": [pixel.x, pixel.y]})
		motion_samples.append({"room": room_name, "frame": frame_index, "centres": centers})


func capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		push_error("Run with graphics and -- <fresh absolute output directory>")
		quit(1)
		return
	out_dir = args[0]
	if not out_dir.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out_dir) != OK:
		push_error("Expected writable absolute output directory")
		quit(1)
		return
	if not DirAccess.get_files_at(out_dir).is_empty():
		push_error("Choose an empty output directory")
		quit(1)
		return
	scene = INSPECTION.instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process_input(false)
	stage = scene.stage
	exhibits = scene.exhibits
	scene.hud.has_reticle = false
	scene.hud.queue_redraw()
	# Godot's viewport readback uses the renderer's target format. Match the
	# sheet format to the actual source for faithful Image.blit_rect copies.
	var initial := await render_frame()
	contact_sheet = Image.create_empty(CROP_SIZE.x * exhibits.actors.size(),
		CROP_SIZE.y * CROP_REGIONS.size() * scene.Profiles.SIZES.size(), false, initial.get_format())
	clearance = Image.create_empty(CROP_SIZE.x * 4, CROP_SIZE.y * 6, false, initial.get_format())
	orb_contacts = Image.create_empty(CROP_SIZE.x * 8, CROP_SIZE.y * 4, false, initial.get_format())
	for index in scene.Profiles.SIZES.size():
		await capture_room(index)
	if samples.size() != 308:
		failures.append("expected 292 original samples plus 16 enemy orb tangent controls")
	save_image(contact_sheet, "contact-sheet.png")
	save_image(clearance, "clearance.png")
	save_image(orb_contacts, "orb-contacts.png")
	for index in [2, 3]:
		await capture_motion(index)
	var motion_output := FileAccess.open(out_dir.path_join("motion.json"), FileAccess.WRITE)
	if not motion_output:
		failures.append("write motion.json")
	else:
		motion_output.store_line(JSON.stringify({"fps": MOTION_FPS, "period_s": exhibits.MOTION_PERIOD,
			"crop_xywh": [MOTION_RECT.position.x, MOTION_RECT.position.y, MOTION_RECT.size.x, MOTION_RECT.size.y],
			"assets": ["Player", "Y", "N"], "samples": motion_samples}, "\t"))
		motion_output.close()
	var report := {"engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"device": RenderingServer.get_video_adapter_name(),
		"viewport": [stage.size.x, stage.size.y], "msaa_3d_enum": stage.msaa_3d,
		"entity_order": exhibits.LABELS, "crop_regions": CROP_REGIONS, "samples": samples, "failures": failures}
	var output := FileAccess.open(out_dir.path_join("samples.json"), FileAccess.WRITE)
	if not output:
		push_error("Could not write samples.json")
		quit(1)
		return
	output.store_line(JSON.stringify(report, "\t"))
	output.close()
	print("P2E1_RENDER rows=", samples.size(), " failures=", failures)
	quit(0 if failures.is_empty() else 1)
