extends SceneTree

# Run with a graphics driver to read back the generated warning mesh surfaces.
const Scan := preload("res://scenes/visual_tests/p2_e/boss/scan.gd")
const MODEL := "res://assets/boss/panda_core.tscn"
const R1_EXPECTED_LEAD := 1.65
var failures: Array[String] = []
var observations := {}


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)


func run() -> void:
	var packed := load(MODEL) as PackedScene
	if not packed:
		quit(1)
		return
	var boss := packed.instantiate() as Node3D
	root.add_child(boss)
	boss.position = Vector3(0, 0, -2)
	var scan := Scan.new()
	root.add_child(scan)
	scan.configure(boss)
	var facing := boss.global_basis
	var tip_positions: Array[Vector3] = []
	for i in 3:
		tip_positions.append(boss.call("get_tip_world", i))
	var tip_levels := {}
	for t: float in [0.0, 0.299, 0.30]:
		scan.sample(t, Vector3(0, 0, 10))
		var levels := []
		for i in 3:
			var tip: MeshInstance3D = boss.find_child("Tip%d" % i, true, false)
			var mat := tip.get_active_material(0) as StandardMaterial3D
			expect(mat.emission_enabled == (t < 0.30), "three physical tips emit only during charge")
			expect(tip_positions[i].is_equal_approx(boss.call("get_tip_world", i)),
				"charge leaves physical tip in place")
			levels.append(mat.emission_energy_multiplier)
		tip_levels[str(t)] = levels
	for target in [Vector3(0, 0, 10), Vector3(13, 0, 10.6), Vector3(-7, 0, -10.8)]:
		var wall := inspect_direction(scan, target)
		observations[str(target)] = wall
	expect(facing.is_equal_approx(boss.global_basis), "model facing retained for all aim samples")
	var nodes_before := get_node_count()
	for cycle in 30:
		scan.reset_preview()
		scan.sample(0.15, Vector3.ZERO)
		scan.sample(0.30, Vector3(0, 0, 10))
		scan.sample(1.75, Vector3.RIGHT)
		scan.reset_preview()
		expect(scan.starts.is_empty() and scan.distances.is_empty() and not scan.locked, "lock reset")
		expect(visible_count(scan.shots) == 0 and visible_count(scan.paths) == 0, "cancel hides fixture")
		for path in scan.paths:
			expect(path.mesh == null, "cancel releases warning geometry")
	expect(get_node_count() == nodes_before, "bounded node pool across 30 replays")
	var report := {"engine": Engine.get_version_info().string,
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"revision": "P2-E.2-R1", "boss_resource": MODEL, "time_origin_phase_III_seconds": 5.5,
		"muzzle_lead_from_asset": scan.launch_plane.get_meta("preview_muzzle_lead"),
		"flight_height": scan.launch_plane.global_position.y,
		"tip_world_xyz": tip_positions.map(func(p: Vector3): return [p.x, p.y, p.z]),
		"scope": "Visual B05 excerpt. The display retires a sphere at the near face of the wall.",
		"local_charge_lock_seconds": [0.0, 0.30], "local_volley_seconds": [1.50, 1.66, 1.82],
		"tip_emission_energy_at_seconds": tip_levels, "cancel_replay_cycles": 30,
		"pool_nodes_before_after": [nodes_before, get_node_count()],
		"measurements": observations, "failures": failures}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):
			var output := FileAccess.open(arg.trim_prefix("--report="), FileAccess.WRITE)
			if output == null:
				push_error("Could not write requested report")
				quit(1)
				return
			output.store_line(JSON.stringify(report, "\t"))
			output.close()
	print("P2_E2_B05 ", JSON.stringify(report))
	scan.free()
	boss.free()
	quit(0 if failures.is_empty() else 1)


func visible_count(nodes: Array) -> int:
	var count := 0
	for node: Node3D in nodes:
		count += int(node.visible)
	return count


func inspect_direction(scan: Scan, target: Vector3) -> Dictionary:
	var boss_position := Vector2(0, -2)
	var aim := boss_position.direction_to(Vector2(target.x, target.z))
	var across := Vector2(aim.y, -aim.x)
	var moved := target + Vector3(2, 0, -1)
	scan.reset_preview()
	scan.sample(0.299, moved)
	expect(visible_count(scan.paths) == 0 and visible_count(scan.shots) == 0, "only tips during charge")
	scan.sample(0.3, target)
	expect(visible_count(scan.paths) == 3 and visible_count(scan.shots) == 0, "three warnings at lock")
	var starts := scan.starts.duplicate()
	var widths := []
	var start_points := []
	var distances_to_wall := []
	for lane in 3:
		var path := scan.paths[lane]
		var expected_start := boss_position + aim * R1_EXPECTED_LEAD + across * (lane - 1) * 1.8
		expect(expected_start.distance_to(scan.starts[lane]) < 0.0001, "locked lane spacing and muzzle lead")
		start_points.append([scan.starts[lane].x, scan.flight_height, scan.starts[lane].y])
		var shot := scan.shots[lane]
		var body: MeshInstance3D = shot.get_node("Body")
		var gen := path.mesh.surface_get_arrays(0)
		if gen.is_empty() or gen[Mesh.ARRAY_VERTEX] == null:
			expect(false, "warning vertex readback requires graphics driver")
			return {}
		var vertices: PackedVector3Array = gen[Mesh.ARRAY_VERTEX]
		var minimum := INF
		var maximum := -INF
		var along_min := INF
		var stripes: Array[Vector2] = []
		# Two triangles per dash/stripe. Read all rendered vertices and the first dash grouping.
		for i in range(0, vertices.size(), 6):
			var lo := INF
			var hi := -INF
			for j in 6:
				var v := path.to_global(vertices[i + j])
				var relative := Vector2(v.x, v.z) - expected_start
				var offset := relative.dot(across)
				along_min = minf(along_min, relative.dot(aim))
				lo = minf(lo, offset)
				hi = maxf(hi, offset)
				expect(absf(v.x) <= 14.5 and absf(v.z) <= 12.5 and absf(v.y - 0.58) < 0.0001,
					"warning inside XL at projectile plane")
			minimum = minf(minimum, lo)
			maximum = maxf(maximum, hi)
			if i == 0 or (lane == 1 and i == 6):
				stripes.append(Vector2(lo, hi))
		var diameter: float = body.mesh.get_aabb().size.x * body.global_basis.x.length()
		var width := maximum - minimum
		expect(absf(along_min) < 0.0001, "first dash begins at independently predicted spawn")
		expect(absf(diameter - 0.885) < 0.0001 and absf(width - diameter) < 0.0001,
			"body diameter agrees with rendered warning geometry")
		if lane == 1:
			expect(stripes[0].y < -0.1 and stripes[1].x > 0.1, "two distinct purple strips")
		else:
			expect(stripes[0].x < -0.4 and stripes[0].y > 0.4, "one full-width orange strip")
		var end := scan.starts[lane] + aim * scan.distances[lane]
		var clearance := minf(14.5 - absf(end.x), 12.5 - absf(end.y))
		expect(absf(clearance - diameter / 2) < 0.0001, "last visible centre tangent to room boundary")
		distances_to_wall.append(scan.distances[lane])
		widths.append(width)
	var times := [1.499, 1.50, 1.659, 1.66, 1.819, 1.82, 1.89, 5.5]
	var emitted := [0, 3, 3, 6, 6, 9, 9, 0]
	var counts := []
	var max_error := 0.0
	for k in times.size():
		var t: float = times[k]
		scan.sample(t, moved)
		var count := visible_count(scan.shots)
		counts.append(count)
		expect(count == emitted[k], "three volleys at exact specified times")
		expect(visible_count(scan.paths) == (3 if t < 1.82 else 0), "warning removed on last emission")
		expect(starts == scan.starts and scan.direction.is_equal_approx(aim), "post-lock target does not retarget")
		for j in 9:
			var shot := scan.shots[j]
			if shot.visible:
				var lane := j % 3
				var launch_t: float = [1.50, 1.66, 1.82][floori(j / 3.0)]
				var predicted := boss_position + aim * (R1_EXPECTED_LEAD + 10.0 * (t - launch_t)) + across * (lane - 1) * 1.8
				max_error = maxf(max_error, shot.global_position.distance_to(Vector3(predicted.x, 0.58, predicted.y)))
				expect(shot.scene_file_path.ends_with("/n.tscn" if lane == 1 else "/y.tscn"),
					"shared YNY resources")
	expect(max_error < 0.0001, "straight flight at 10 units/s")
	return {"warning_world_widths": widths, "lane_starts_xyz": start_points, "tangent_travel_units": distances_to_wall,
		"observed_at_seconds": times, "visible_shots": counts, "max_trajectory_error_units": max_error}
