extends SceneTree

# Run the same sampler in each imported project. The temporary snapshot retains full
# float positions; the small review report contains counts and the maximum residual.
const ASSET := "res://assets/boss/panda_core.glb"
const SCALE_FACTOR := 0.75
const TOLERANCE := 0.00001


func _initialize() -> void:
	run.call_deferred()


func imported_surfaces() -> Dictionary:
	var model := (load(ASSET) as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var surfaces := {}
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(i)
			var material := part.get_active_material(i)
			var key := "%s/%d" % [model.get_path_to(part), i]
			surfaces[key] = {
				"vertices": part.global_transform * PackedVector3Array(arrays[Mesh.ARRAY_VERTEX]),
				"indices": arrays[Mesh.ARRAY_INDEX],
				"material": material.resource_name
			}
	model.free()
	return surfaces


func compare(before: Dictionary, after: Dictionary) -> Dictionary:
	var failures: Array[String] = []
	var results := []
	var max_error := 0.0
	var total := 0
	if before.size() != after.size():
		failures.append("surface count")
	for key in before:
		if not after.has(key):
			failures.append("missing " + key)
			continue
		var a: Dictionary = before[key]
		var b: Dictionary = after[key]
		var vertices: PackedVector3Array = b.vertices
		var old: PackedVector3Array = a.vertices
		if vertices.size() != old.size():
			failures.append("vertex count " + key)
			continue
		var same_indices: bool = a.indices == b.indices
		var same_binding: bool = a.material == b.material
		var worst := 0.0
		for i in vertices.size():
			worst = maxf(worst, vertices[i].distance_to(old[i] * SCALE_FACTOR))
		max_error = maxf(max_error, worst)
		total += vertices.size()
		if worst > TOLERANCE or not same_indices or not same_binding:
			failures.append("surface inheritance " + key)
		results.append({"surface": key, "world_vertices": vertices.size(), "max_error_units": worst,
				"indices_match": same_indices, "material_binding_matches": same_binding})
	return {"method": "Compare imported LOD0 vertex i in world space to first-look vertex i times 0.75 about the grounded origin, in neutral pose.",
			"engine": Engine.get_version_info().string, "surface_count": results.size(),
			"world_vertices": total, "max_error_units": max_error, "tolerance_units": TOLERANCE,
			"surfaces": results, "failures": failures}


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args[1].is_absolute_path():
		push_error("Use -- snapshot <new absolute file> or -- compare <snapshot> <report>.")
		quit(1)
		return
	var current := imported_surfaces()
	if args[0] == "snapshot" and args.size() == 2 and not FileAccess.file_exists(args[1]):
		var snapshot := FileAccess.open(args[1], FileAccess.WRITE)
		if snapshot and not current.is_empty():
			snapshot.store_var(current)
			snapshot.close()
			print("BOSS_SCALE reference surfaces=", current.size())
			quit(0)
			return
	elif args[0] == "compare" and args.size() == 3 and args[2].is_absolute_path():
		var file := FileAccess.open(args[1], FileAccess.READ)
		if file:
			var before: Dictionary = file.get_var()
			file.close()
			var report := compare(before, current)
			var dest := FileAccess.open(args[2], FileAccess.WRITE)
			if dest and not before.is_empty():
				dest.store_line(JSON.stringify(report, "\t"))
				dest.close()
				print("BOSS_SCALE compared=", report.world_vertices, " failures=", report.failures)
				quit(0 if report.failures.is_empty() else 1)
				return
	push_error("Review inputs and output file permissions.")
	quit(1)
