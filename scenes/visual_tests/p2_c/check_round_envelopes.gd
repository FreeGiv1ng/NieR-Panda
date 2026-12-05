extends SceneTree

# 临时副本中运行。比较同一实际像素的空房、主体与短尾、含外晕三帧。
const M := preload("res://scenes/visual_tests/p2_b/inspection.tscn")
const SHOTS := [
	preload("res://assets/projectiles/p2_c/player.tscn"),
	preload("res://assets/projectiles/p2_c/y.tscn"),
	preload("res://assets/projectiles/p2_c/n.tscn")
]
const LABELS := ["player", "y", "n"]
var viewport: SubViewport
var camera: Camera3D


func _initialize() -> void:
	run.call_deferred()


func take() -> Image:
	for i in 5:
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func difference(a: Color, b: Color) -> int:
	return roundi(255.0 * maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))))


func sample(shot: Node3D, empty: Image, without_halo: Image, with_halo: Image) -> Dictionary:
	var body := shot.get_node("Body") as MeshInstance3D
	var mesh := TriangleMesh.new()
	mesh.create_from_faces(body.global_transform * body.mesh.get_faces())
	var centre := Vector2i(camera.unproject_position(shot.global_position).round())
	var body_centres: Array[Vector2i] = []
	var halo_centres: Array[Vector2i] = []
	var any_delta_max := 0
	var halo_delta_max := 0
	for y in range(centre.y - 40, centre.y + 40):
		for x in range(centre.x - 40, centre.x + 40):
			var xy := Vector2i(x, y)
			var ray := camera.project_ray_normal(Vector2(xy) + Vector2(0.5, 0.5))
			var color := with_halo.get_pixelv(xy)
			any_delta_max = maxi(any_delta_max, difference(color, empty.get_pixelv(xy)))
			if not mesh.intersect_ray(camera.global_position, ray).is_empty():
				body_centres.append(xy)
				continue
			var delta := difference(color, without_halo.get_pixelv(xy))
			halo_delta_max = maxi(halo_delta_max, delta)
			if delta >= 8:
				halo_centres.append(xy)
	var farthest := 0.0
	for outer in halo_centres:
		var nearest := INF
		for inner in body_centres:
			nearest = minf(nearest, Vector2(outer - inner).length())
		farthest = maxf(farthest, nearest)
	return {"centre_xz": [shot.position.x, shot.position.z],
		"max_delta_against_empty": any_delta_max, "max_exterior_halo_delta": halo_delta_max,
		"exterior_halo_pixels_delta_ge_8": halo_centres.size(),
		"furthest_distance_to_body_pixel_centres_px": snappedf(farthest, 0.01)}


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		quit(1)
		return
	var scene := M.instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process_input(false)
	scene.hud.set_reticle(Vector2(820, 480))
	viewport = scene.get_node("Stage")
	camera = viewport.get_camera_3d()
	var room := viewport.get_node("Room")
	var actors: Array[Node3D] = []
	for pack: PackedScene in SHOTS:
		var instance := pack.instantiate() as Node3D
		if instance.get_node_or_null("Halo") == null:
			push_error("Expected a named visual Halo on every R2 projectile")
			quit(1)
			return
		room.add_child(instance)
		instance.hide()
		actors.append(instance)
	for i in 32:
		await RenderingServer.frame_post_draw
	var empty := await take()
	var rows := {}
	var failures: Array[String] = []
	for region in ["floor", "near_contact", "enclosed"]:
		for i in actors.size():
			var z := 0.0
			var y := 0.58
			if region == "near_contact":
				var body := actors[i].get_node("Body") as MeshInstance3D
				z = 8.5 - (body.global_transform * body.mesh.get_aabb()).size.z * 0.5
			elif region == "enclosed":
				# The enlarged halo exceeds a unit cube. Bury the probe below
				# the wall top and behind its front face for a full depth control.
				z = 8.96
				y = 0.44
			actors[i].position = Vector3([-5.0, 3.0, 6.0][i], y, z)
			actors[i].show()
			actors[i].get_node("Halo").hide()
		var without_halo := await take()
		for shot in actors:
			shot.get_node("Halo").show()
		var with_halo := await take()
		var values := {}
		for i in actors.size():
			var measured := sample(actors[i], empty, without_halo, with_halo)
			if region == "enclosed" and measured.max_delta_against_empty > 0:
				failures.append(LABELS[i] + " inside wall changed visible pixels")
			values[LABELS[i]] = measured
		rows[region] = values
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	if not report:
		quit(1)
		return
	report.store_line(JSON.stringify({"rows": rows, "failures": failures}, "\t"))
	report.close()
	print("P2-C-R2 halo probe: ", failures)
	quit(0 if failures.is_empty() else 1)
