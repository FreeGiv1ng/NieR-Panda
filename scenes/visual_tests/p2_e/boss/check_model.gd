extends SceneTree

const BOSS_PATH := "res://assets/boss/panda_core.tscn"
const GLB_PATH := "res://assets/boss/panda_core.glb"
const GROUPS := {"CoreParts": 1, "MaskParts": 7, "EarParts": 4, "ClawParts": 8, "IncenseParts": 9}
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func xyz(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func envelope(node: Node3D) -> Dictionary:
	# Measure transformed render vertices, not the eight corners of a rotated box.
	var low := Vector3(INF, INF, INF)
	var high := -low
	var footprint := 0.0
	var triangles := 0
	var vertices := 0
	var names := []
	var parts := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		parts.push_front(node)
	for part: MeshInstance3D in parts:
		names.append(str(part.name))
		verify(part.mesh != null and part.mesh.get_surface_count() == 1, "%s single surface" % part.name)
		var arrays := part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		@warning_ignore("integer_division")
		triangles += (points.size() if indices.is_empty() else indices.size()) / 3
		vertices += points.size()
		for vertex in points:
			var pos := part.to_global(vertex)
			low = low.min(pos)
			high = high.max(pos)
			footprint = maxf(footprint, Vector2(pos.x, pos.z).length())
	verify(vertices > 0, "measurable geometry in %s" % node.name)
	return {"size_xyz": xyz(high-low), "min_xyz": xyz(low), "max_xyz": xyz(high),
		"max_xz_distance_from_root": footprint, "meshes": names, "vertices": vertices, "triangles": triangles}


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass one writable JSON output path after --")
		quit(1)
		return
	var boss = load(BOSS_PATH).instantiate()
	root.add_child(boss)
	var model: Node3D = boss.get_node("Model")
	var layers := {}
	for key: String in GROUPS:
		var group: Node3D = model.find_child(key, true, false)
		layers[key] = envelope(group)
		verify(layers[key].meshes.size() == GROUPS[key], "%s mesh count" % key)
	var imported := envelope(model)
	var core: MeshInstance3D = model.find_child("Core", true, false)
	var baseline := core.get_active_material(0)
	verify(baseline is BaseMaterial3D, "core PBR")
	for size: float in layers.CoreParts.size_xyz:
		verify(absf(size - 3.0) < .001, "three-unit core")
	verify(imported.meshes.size() == 29, "all imported surfaces")
	verify(boss.transform.is_equal_approx(Transform3D.IDENTITY) and absf(imported.min_xyz[1]) < .0001,
		"identity wrapper anchored at floor")
	var shell: MeshInstance3D = boss.get_node("ProtectionGrid")
	var shell_mesh := shell.mesh as SphereMesh
	verify(shell_mesh != null and is_equal_approx(shell_mesh.radius, 1.54125) and
		is_equal_approx(shell_mesh.height, 2.0 * shell_mesh.radius), "scaled spherical protection envelope")
	var core_center := core.to_global(core.get_aabb().get_center())
	var hit: Marker3D = boss.get_node("Reference/HitRegion")
	var launch: Marker3D = boss.get_node("Reference/LaunchPlane")
	verify(shell.global_position.is_equal_approx(core_center) and hit.global_position.is_equal_approx(core_center),
		"shell and transfer destination centred on the render core")
	verify(launch.position.is_equal_approx(Vector3(0.0, 0.58, 0.0))
		and is_equal_approx(launch.get_meta("preview_muzzle_lead"), 1.65), "independent B05 flight reference")
	verify(boss.find_children("*", "CollisionObject3D", true, false).is_empty(), "visual-only wrapper")
	var ref: Node3D = boss.get_node("Reference/MovementBlock")
	verify(is_equal_approx(ref.get_meta("reference_radius"), 1.5) and ref.position.is_zero_approx(),
		"floor-centred 1.5-unit preview reference")

	var poses := []
	for state in 5:
		boss.set_visual_state(state)
		var shielded := state == 1 or state == 2
		var cage: MeshInstance3D = boss.get_node("ProtectionGrid")
		verify(cage.visible == shielded, "cage pose %d" % state)
		var mat := core.get_active_material(0)
		if shielded:
			verify(mat is BaseMaterial3D and mat.albedo_color.v > .8, "white protected PBR")
		elif state == 4:
			verify(mat is ShaderMaterial and not mat.shader.code.contains("EMISSION"), "non-emissive critical surface")
		else:
			verify(mat == baseline, "restored core PBR")
		poses.append({"state": state, "grid": cage.visible, "core_material_class": mat.get_class()})

	var tips := []
	for i in 3:
		boss.set_tip_charge(i, 1.0)
		for j in 3:
			var tip: MeshInstance3D = model.find_child("Tip%d" % j, true, false)
			var material: BaseMaterial3D = tip.get_active_material(0)
			verify(material.emission_enabled == (i == j), "independent tip %d vs %d" % [i, j])
		var tip_data := envelope(model.find_child("Tip%d" % i, true, false))
		tip_data.center = xyz(boss.get_tip_world(i))
		tips.append(tip_data)
		boss.set_tip_charge(i, 0.0)

	var dissolves := {}
	boss.set_tip_charge(1, .75)
	for layer: StringName in boss.LAYERS:
		var group: Node3D = model.find_child(boss.LAYERS[layer], true, false)
		var selected := group.find_children("*", "MeshInstance3D", true, false)
		var before_materials := []
		for part: MeshInstance3D in selected:
			before_materials.append(part.get_active_material(0))
		boss.set_layer_dissolve(layer, .38)
		for part: MeshInstance3D in selected:
			verify(is_equal_approx(part.get_instance_shader_parameter(&"fx_removed"), .38), "partial P2-D grid mask")
		boss.set_layer_dissolve(layer, 1.0)
		var hidden := 0
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if not part.visible:
				hidden += 1
		verify(hidden == selected.size(), "only selected layer hidden")
		boss.set_layer_dissolve(layer, 0.0)
		for j in selected.size():
			verify(selected[j].visible and selected[j].get_active_material(0) == before_materials[j],
				"restore selected layer material and geometry")
		dissolves[layer] = hidden
	var charged: BaseMaterial3D = model.find_child("Tip1", true, false).get_active_material(0)
	verify(charged.emission_enabled and is_equal_approx(charged.emission_energy_multiplier, 2.625),
		"restore charged tip after incense dissolve")
	boss.set_tip_charge(1, 0.0)
	var comparisons := {}
	for asset in ["models/p2_c/sphere", "models/p2_c/cleaner", "projectiles/p2_c/player",
			"projectiles/p2_c/y", "projectiles/p2_c/n"]:
		var instance := (load("res://assets/%s.tscn" % asset) as PackedScene).instantiate() as Node3D
		root.add_child(instance)
		var geom: Node3D = instance.get_node("Body") if asset.begins_with("projectiles/") else instance
		comparisons[asset] = envelope(geom).size_xyz
		instance.free()
	var results := {"asset": "AS-C05", "method": "Godot imported LOD0 vertices transformed to world X/Y/Z; grounded identity wrapper",
		"sha256_glb": FileAccess.get_sha256(GLB_PATH), "reference_radius": ref.get_meta("reference_radius"),
		"motion_block_xz_origin": xyz(ref.position), "hit_reference": xyz(boss.get_node("Reference/HitRegion").position),
		"launch_reference": xyz(boss.get_node("Reference/LaunchPlane").position), "geometry_groups": layers,
		"preview_muzzle_lead": launch.get_meta("preview_muzzle_lead"),
		"shell_radius": shell_mesh.radius, "shell_center": xyz(shell.global_position),
		"core_center": xyz(core_center), "version": "P2-E.2-R1",
		"overall_model": imported, "tips": tips, "states": poses, "independent_dissolve_meshes_tested": dissolves,
		"comparison_size_xyz": comparisons, "errors": failures, "godot": Engine.get_version_info().string}
	boss.free()
	var out := FileAccess.open(args[0], FileAccess.WRITE)
	if out == null:
		push_error("Could not write model report")
		quit(1)
		return
	out.store_line(JSON.stringify(results, "  "))
	out.close()
	print("PANDA CORE model errors: ", failures.size())
	quit(0 if failures.is_empty() else 1)
