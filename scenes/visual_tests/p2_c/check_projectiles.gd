extends SceneTree
## Run with the graphical Forward+ renderer. The final argument is the output folder.

const ROOM := preload("res://scenes/visual_tests/p2_b/room.tscn")
const PLAYER := preload("res://assets/projectiles/p2_c/player.tscn")
const Y_SHOT := preload("res://assets/projectiles/p2_c/y.tscn")
const N_SHOT := preload("res://assets/projectiles/p2_c/n.tscn")
const SPHERE_ENEMY := preload("res://assets/models/p2_c/sphere.tscn")

var problems: Array[String] = []
var destination: String


func _initialize() -> void:
	call_deferred("_measure")


func _check(condition: bool, detail: String) -> void:
	if not condition:
		problems.append(detail)


func _frame(view: SubViewport) -> Image:
	for index in 4:
		await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func _save(frame: Image, filename: String) -> void:
	_check(frame.save_png(destination.path_join(filename)) == OK, "write " + filename)


func _measure() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Pass an existing output directory after --")
		quit(1)
		return
	destination = args[0]
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var room := ROOM.instantiate() as Node3D
	view.add_child(room)
	var camera := room.get_node("Camera3D") as Camera3D
	var shots: Array[Node3D] = []
	var counts := {}
	for scene: PackedScene in [PLAYER, Y_SHOT, N_SHOT]:
		var shot := scene.instantiate() as Node3D
		room.add_child(shot)
		shot.position = Vector3((shots.size() - 1) * 1.1, 0.58, 0.0)
		var triangles := 0
		for node: MeshInstance3D in shot.find_children("*", "MeshInstance3D", true, false):
			_check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "shadow " + str(shot.name))
			triangles += node.mesh.get_faces().size() / 3
		_check(shot.find_children("*", "CollisionObject3D", true, false).is_empty(), "collision " + str(shot.name))
		_check(shot.find_children("*", "Light3D", true, false).is_empty(), "per-shot light " + str(shot.name))
		counts[shot.name] = triangles
		shots.append(shot)
	var player_body := shots[0].get_node("Body") as MeshInstance3D
	var body_bounds := player_body.transform * player_body.mesh.get_aabb()
	_check(body_bounds.size.is_equal_approx(Vector3(0.22, 0.22, 0.52)), "player body dimensions")
	_check(is_equal_approx(player_body.rotation.z, PI / 4), "45 degree roll")
	var tail := shots[0].get_node("Trail") as MeshInstance3D
	var tail_bounds := tail.transform * tail.mesh.get_aabb()
	_check(is_equal_approx(tail_bounds.position.z, 0.26) and is_equal_approx(tail_bounds.end.z, 0.40), "trail attachment")
	var y_body := shots[1].get_node("Body") as MeshInstance3D
	var n_body := shots[2].get_node("Body") as MeshInstance3D
	_check(y_body.mesh == n_body.mesh, "shared sphere mesh")
	var sphere_enemy := SPHERE_ENEMY.instantiate() as Node3D
	room.add_child(sphere_enemy)
	var core := sphere_enemy.find_child("Core", true, false) as MeshInstance3D
	var core_size := (core.global_transform * core.mesh.get_aabb()).size
	sphere_enemy.free()
	var sphere_bounds := (y_body.global_transform * y_body.mesh.get_aabb()).size
	_check(sphere_bounds.is_equal_approx(core_size * 0.75), "Y is 75% of the actual sphere enemy")
	_check(sphere_bounds.is_equal_approx((n_body.global_transform * n_body.mesh.get_aabb()).size), "Y/N world dimensions")
	var halos := {}
	for shot in [shots[1], shots[2]]:
		var halo := shot.get_node_or_null("Halo") as MeshInstance3D
		if halo == null:
			continue  # 首轮复测件只有实体球。
		var body := shot.get_node("Body") as MeshInstance3D
		_check(halo.mesh == body.mesh and halo.position == body.position, "concentric shared halo mesh")
		var diameter := (halo.transform * halo.get_aabb()).size
		halos[shot.name] = {"diameter": diameter.x, "body_diameter": sphere_bounds.x,
			"triangles_body": body.mesh.get_faces().size() / 3}
	_check(halos.size() == 0 or halos.size() == 2, "consistent enemy projectile revision")
	var player_halo := shots[0].get_node_or_null("Halo") as MeshInstance3D
	if player_halo:
		_check(player_halo.transform.is_equal_approx(player_body.transform), "concentric player halo")
		var padding := (player_halo.get_aabb().size - player_body.get_aabb().size) / 2
		halos[shots[0].name] = {"padding_local_xyz": [padding.x, padding.y, padding.z]}
	shots[0].rotation.y = deg_to_rad(74.0)
	var frame: Image = await _frame(view)
	_save(frame, "scale.png")
	# Preserve the native raster. The close-up below uses an inspection camera.
	var center := Vector2i(camera.unproject_position(shots[1].position))
	_save(frame.get_region(Rect2i(center - Vector2i(112, 36), Vector2i(224, 72))), "native-crop.png")
	if args.size() > 1:
		await _capture_motion(view, camera, shots, args[1])
		for i in shots.size():
			shots[i].position = Vector3((i - 1) * 1.1, 0.58, 0.0)
		shots[0].rotation.y = deg_to_rad(74.0)
	camera.position = Vector3(0, 0.58, 0) + camera.basis.z * 4.0
	frame = await _frame(view)
	_save(frame.get_region(Rect2i(260, 348, 1400, 384)), "detail.png")
	var report := {
		"device": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"body_center_y": 0.58, "shot_yaw_degrees": 74.0,
		"triangles_all_visible_meshes": counts, "halo_geometry": halos, "dimensions_xyz": {
			"player_rolled": [body_bounds.size.x, body_bounds.size.y, body_bounds.size.z],
			"enemy": [sphere_bounds.x, sphere_bounds.y, sphere_bounds.z], "trail_length": tail_bounds.size.z
		},
		"images": {"scale": "1920x1080, inherited M camera",
			"native-crop": "224x72 pixels from scale.png, no resampling",
			"detail": "68 degree lens, distance 4, 1400x384 pixel crop"},
		"failures": problems
	}
	var file := FileAccess.open(destination.path_join("geometry.json"), FileAccess.WRITE)
	if file:
		file.store_line(JSON.stringify(report, "\t"))
		file.close()
	else:
		problems.append("write report")
	root.remove_child(view)
	view.free()
	print("P2-C projectiles: ", problems)
	quit(int(not problems.is_empty()))


func _capture_motion(view: SubViewport, camera: Camera3D, shots: Array[Node3D], folder: String) -> void:
	# Exact sample times avoid conflating capture or encoder latency with flight speed.
	# Historical trajectory: centres remain 0.60 units apart, also on overlap.
	var start := Vector3(-8, 0.58, 0)
	shots[0].rotation.y = -PI / 2.0
	var center := Vector2i(camera.unproject_position(Vector3(0, 0.58, 0)))
	var region := Rect2i(center - Vector2i(430, 54), Vector2i(860, 108))
	for index in 50:
		var t := float(index) / 50.0
		shots[0].position = start + Vector3(16.0 * t, 0, -0.48)
		shots[1].position = Vector3(-2.8 + 5.0 * t, 0.58, 0.48)
		shots[2].position = shots[1].position + Vector3.RIGHT * 0.60
		await RenderingServer.frame_post_draw
		var crop := view.get_texture().get_image().get_region(region)
		var path := folder.path_join("motion-%02d.png" % index)
		_check(crop.save_png(path) == OK, "write motion frame %d" % index)
	var body := shots[1].get_node("Body") as MeshInstance3D
	var geometry := FileAccess.open(folder.path_join("pair-geometry.json"), FileAccess.WRITE)
	_check(geometry != null, "write motion geometry")
	if geometry:
		geometry.store_line(JSON.stringify({
			"diameter": (body.global_transform * body.mesh.get_aabb()).size.x,
			"spacing": shots[1].position.distance_to(shots[2].position)
		}))
		geometry.close()
	# 同机位空场用于测量包含辉光在内的可见弹隙。
	for shot in shots:
		shot.hide()
	var empty_frame := await _frame(view)
	_check(empty_frame.get_region(region).save_png(folder.path_join("empty.png")) == OK, "write empty field")
	for shot in shots:
		shot.show()
