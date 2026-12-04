extends SceneTree

# 从独立进程加载测试场景；用户参数可选传入一个 PNG 路径。
const STAGE = "res://scenes/visual_tests/p2_a/inspection.tscn"
const EPS = 0.001
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)


func near_vec(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) <= EPS


func inspect_part(wrapper: Node3D, part_name: String, corner: Vector3, size: Vector3, mat_name: String) -> void:
	var part := wrapper.find_child(part_name, true, false) as MeshInstance3D
	check(part != null, "missing mesh: " + part_name)
	if not part:
		return
	var relative := wrapper.global_transform.affine_inverse() * part.global_transform
	var mesh := part.mesh
	check(relative.is_equal_approx(Transform3D.IDENTITY), part_name + ": unexpected relative transform")
	check(mesh != null and mesh.get_surface_count() == 1, part_name + ": expected one surface")
	if not mesh or mesh.get_surface_count() != 1:
		return
	var bounds := relative * mesh.get_aabb()
	check(near_vec(bounds.position, corner) and near_vec(bounds.size, size), part_name + ": bounds " + str(bounds))
	var mat := part.get_active_material(0) as BaseMaterial3D
	check(mat != null, part_name + ": missing PBR material")
	if not mat:
		return
	check(mat.resource_name == mat_name, part_name + ": unexpected material name " + mat.resource_name)
	check(absf(mat.roughness - 0.68) < 0.01 and mat.metallic < 0.01, part_name + ": unexpected PBR values")
	var color := mat.albedo_color
	var average := (color.r + color.g + color.b) / 3.0
	check(average > 0.7 if mat_name == "Ceramic_White" else average < 0.4, part_name + ": unexpected albedo")
	var surface := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	check(not vertices.is_empty() and normals.size() == vertices.size(), part_name + ": vertex/normal arrays")
	if normals.size() != vertices.size() or vertices.is_empty():
		return
	var bevel_normals := 0
	var side_normals := 0
	var tip_found := false
	var valid_normals := true
	var corners_at_joint := {}
	for i in vertices.size():
		var v := vertices[i]
		var n := normals[i]
		valid_normals = valid_normals and v.is_finite() and n.is_finite() and absf(n.length() - 1.0) < 0.005
		if part_name == "Cube_Bevel" and n.abs()[n.abs().max_axis_index()] < 0.992:
			bevel_normals += 1
		if part_name == "Cylinder_Dark" and absf(n.y) < 0.01:
			side_normals += 1
			var radial := Vector3(v.x, 0, v.z).normalized()
			valid_normals = valid_normals and n.dot(radial) > 0.9995
		if part_name == "Tip_White" and near_vec(v, Vector3(0, 0.35, -1.10)):
			tip_found = true
		if absf(v.z + 0.45) < EPS and absf(absf(v.x) - 0.45) < EPS and (absf(v.y) < EPS or absf(v.y - 0.7) < EPS):
			corners_at_joint[Vector2i(signi(roundi(100 * v.x)), roundi(v.y / 0.7))] = true
	check(valid_normals, part_name + ": invalid positions or normals")
	match part_name:
		"Cube_Bevel":
			check(bevel_normals > 0 and indices.size() > 36, "missing bevel geometry")
		"Cylinder_Dark":
			check(side_normals >= 64, "missing smooth cylinder side normals")
		"Block_Black", "Tip_White":
			check(corners_at_joint.size() == 4, part_name + ": incomplete joint at z=-0.45")
	if part_name == "Tip_White":
		check(tip_found, "missing -Z apex")
	print("%s %s bounds=%s material=%s albedo=%s roughness=%.3f metallic=%.3f vertices=%d indices=%d bevel_normals=%d radial_normals=%d joint_corners=%d apex=%s" % [
		wrapper.get_path_to(part), relative, bounds, mat.resource_name, color, mat.roughness, mat.metallic,
		vertices.size(), indices.size(), bevel_normals, side_normals, corners_at_joint.size(), tip_found])


func run() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	var packed := load(STAGE) as PackedScene
	if not packed:
		push_error("cannot load " + STAGE)
		quit(1)
		return
	var stage := packed.instantiate() as Node3D
	root.add_child(stage)
	for wrapper_name in ["Cube", "Assembly", "Cylinder"]:
		var wrapper := stage.get_node(NodePath(wrapper_name)) as Node3D
		check(wrapper.basis.is_equal_approx(Basis.IDENTITY), wrapper_name + ": unexpected instance basis")
		print(wrapper.get_path(), " source=", wrapper.scene_file_path, " world=", wrapper.global_transform)
		var count := wrapper.find_children("*", "MeshInstance3D", true, false).size()
		check(count == (2 if wrapper_name == "Assembly" else 1), wrapper_name + ": unexpected mesh count")
	inspect_part(stage.get_node("Cube"), "Cube_Bevel", Vector3(-0.5, 0, -0.5), Vector3.ONE, "Ceramic_White")
	inspect_part(stage.get_node("Assembly"), "Block_Black", Vector3(-0.45, 0, -0.45), Vector3(0.9, 0.7, 1.1), "Carbon_Black")
	inspect_part(stage.get_node("Assembly"), "Tip_White", Vector3(-0.45, 0, -1.1), Vector3(0.9, 0.7, 0.65), "Ceramic_White")
	inspect_part(stage.get_node("Cylinder"), "Cylinder_Dark", Vector3(-0.47, 0, -0.47), Vector3(0.94, 1.1, 0.94), "Graphite_Dark")
	print("renderer=", RenderingServer.get_current_rendering_method(), " driver=", RenderingServer.get_current_rendering_driver_name(),
		" adapter=", RenderingServer.get_video_adapter_name(), " viewport=", root.size, " msaa_3d=", root.msaa_3d)
	check(RenderingServer.get_current_rendering_method() == "forward_plus", "expected Forward+")
	if DisplayServer.get_name() == "headless":
		check(false, "a graphical display is required for this rendering check")
	else:
		for i in 6:
			await RenderingServer.frame_post_draw
		var args := OS.get_cmdline_user_args()
		if not args.is_empty():
			var frame := root.get_texture().get_image()
			check(frame != null and not frame.is_empty(), "failed to read runtime framebuffer")
			if frame != null and not frame.is_empty():
				check(frame.save_png(args[0]) == OK, "failed to save runtime PNG")
				print("capture=", frame.get_size())
	print("P2-A checks ", "PASS" if failures.is_empty() else "FAIL", " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
