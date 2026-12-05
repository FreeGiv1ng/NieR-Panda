extends SceneTree

const ENTRY := preload("res://scenes/visual_tests/p2_e/boss/inspection.tscn")
const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
var failures: Array[String] = []
var tests := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	tests += 1
	if not ok:
		failures.append(label)


func press(viewer: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	viewer._input(event)


func xyz(point: Vector3) -> Array:
	return [point.x, point.y, point.z]


# An independent distance calculation on actual projected mesh triangles,
# evaluating closest points on their edges at the sample's current placement.
func nearest_footprint(cleaner: Node3D, center: Vector2) -> float:
	var distance := INF
	for part: MeshInstance3D in cleaner.find_children("*", "MeshInstance3D", true, false):
		var faces := part.mesh.get_faces()
		for f in range(0, faces.size(), 3):
			for i in 3:
				var a3 := part.to_global(faces[f + i])
				var b3 := part.to_global(faces[f + (i + 1) % 3])
				var a := Vector2(a3.x, a3.z)
				var b := Vector2(b3.x, b3.z)
				var nearest := a
				if not a.is_equal_approx(b):
					nearest = Geometry2D.get_closest_point_to_segment(center, a, b)
				distance = minf(distance, nearest.distance_to(center))
	return distance


func run() -> void:
	var v = ENTRY.instantiate()
	root.add_child(v)
	v.set_process(false)
	v._set_focus(true)
	var report := {
		"engine": Engine.get_version_info().string,
		"display_driver": DisplayServer.get_name(),
		"stage": "P2-E.2-R1",
		"reference_only": "1.5 grid movement disk compared with actual CLEANER triangle footprint in XZ. No gameplay collision shape or damage.",
	}
	var xl := Profiles.create(3)
	check(v.room.clear_rows == 25 and v.room.clear_columns == 29, "XL extents")
	check(v.room.camera.transform.is_equal_approx(xl.get_node("Camera3D").transform), "E.1 XL camera")
	check(is_equal_approx(v.room.camera.fov, 34.5), "vertical FOV")
	xl.free()
	check(v.stage.size == Vector2i(1920, 1080) and v.stage.msaa_3d == Viewport.MSAA_4X, "viewport")
	check(v.boss.position == Vector3(0, 0, -2) and v.cleaner.position == Vector3(0, 0, 10), "opening layout")
	check(v.room.get_node("Walls").get_child_count() == 106 and v.room.get_node("Gates").get_child_count() == 6, "opaque XL ring")
	check(v.boss.find_children("*", "CollisionObject3D", true, false).is_empty(), "no gameplay collision body")
	var radius: float = v.boss.get_node("Reference/MovementBlock").get_meta("reference_radius")
	check(is_equal_approx(radius, 1.5), "new diagnostic radius")
	check(is_equal_approx(v.rear_tangent, 1.99), "rear tangent derived from new disk and actual ship")
	var passes: Array[Dictionary] = []
	for i in 5:
		press(v, KEY_1 + i)
		var linked := i == 2
		check(v.boss.visual_state == i and v.source.visible == linked, "state/source %s" % i)
		check(v.boss.get_node("ProtectionGrid").visible == (i in [1, 2]), "grid %s" % i)
		var count: int = v.transfer.multimesh.visible_instance_count
		check((count > 0) == linked, "actual instance submission %s" % i)
		passes.append({"state": v.STATES[i], "grid": i in [1, 2], "source": v.source.visible,
			"transfer_chips_at_0.31s": count})
		if linked:
			check(v.source.position == Vector3(-8, 0, -4), "documented primary source point")
			var origin: Vector3 = v.source.global_position + Vector3.UP * 0.43
			var target: Vector3 = v.boss.get_node("Reference/HitRegion").global_position
			check(v.transfer.global_position.is_equal_approx(origin), "live source anchor")
			check(target.is_equal_approx(Vector3(0, 1.50, -2)), "R1 recipient at core centre")
			report["transfer_endpoints_xyz"] = {"source": xyz(origin), "recipient": xyz(target)}
			if DisplayServer.get_name() != "headless":
				# Read the first staggered chip just after birth and just before arrival.
				var first_start: float = 0.25 / v.transfer.multimesh.instance_count
				for flight: float in [0.002, 0.998]:
					v.sample_effects(0.63 * (first_start + 0.50 * flight))
					check(v.transfer.multimesh.visible_instance_count > 0, "sampled live chip")
					var local_chip: Vector3 = v.transfer.multimesh.get_instance_transform(0).origin
					var chip: Vector3 = v.transfer.to_global(local_chip)
					var expected := origin.lerp(target, flight)
					check(chip.distance_to(expected) < 0.003, "GPU chip follows actual source and R1 recipient")
					report["transfer_endpoints_xyz"]["chip_at_fraction_%s" % str(flight)] = xyz(chip)
			v.source.hide()
			v.sample_effects(0.31)
			check(v.transfer.multimesh.visible_instance_count == 0 and not v.transfer.visible, "lost source clears submitted chips")
			v.source.show()
			v.sample_effects(0.74)
			check(v.transfer.multimesh.visible_instance_count == 0, "native inter-packet gap")
	report["manual_states"] = passes

	for i in range(1, 5):
		press(v, KEY_TAB)
		check(v.view_index == i % 4 and v.hud.visible == (i == 4), "view %s" % i)
	check(v.room.camera.transform.is_equal_approx(v.xl_transform), "return to exact XL camera")
	var samples: Array[Dictionary] = []
	for i in v.SAMPLES.size():
		var pos3: Vector3 = v.cleaner.global_position
		var clearance := nearest_footprint(v.cleaner, Vector2(0, -2)) - radius
		var expected := "outside"
		var valid := clearance > 0
		if i == 5:
			expected = "tangent"
			valid = absf(clearance) < 0.00002
		elif i == 6:
			expected = "overlap"
			valid = clearance < 0
		elif i == 8:
			check(pos3.is_equal_approx(Vector3(0, 0, -4.49)) and absf(clearance - 0.5) < 0.00002,
				"historical tangent retained at fixed world position")
		check(v.sample_index == i and valid, "sample class %s" % i)
		var positions := []
		for shot: Node3D in v.rounds:
			positions.append(xyz(shot.position) if shot.visible else null)
		samples.append({"position": v.SAMPLES[i], "cleaner_xyz": xyz(pos3), "footprint_clearance": clearance,
			"disk_relation": expected, "white_y_n_positions": positions})
		press(v, KEY_RIGHT)
	report["samples"] = samples
	press(v, KEY_LEFT)
	check(v.sample_index == v.SAMPLES.size() - 1, "reverse sample")
	press(v, KEY_G)
	check(v.ring.visible, "display movement guide")
	press(v, KEY_L)
	check(v.lineup and v.compare_sphere.visible and v.cleaner.position.z == -2.0, "same-z size lineup")
	for shot: Node3D in v.rounds:
		check(shot.visible and shot.position.z == -2.0 and shot.scale == Vector3.ONE, "shot lineup at world scale")
	check(v.rounds[1].get_node("Body").mesh == v.rounds[2].get_node("Body").mesh
		and is_equal_approx(v.rounds[1].get_node("Body").mesh.height, 0.885), "DEC-109 shared round")
	var probe_report := []
	press(v, KEY_P)
	check(v.probing and not v.lineup and not v.scanning, "switch to projectile pass")
	for i in 3:
		var t: float = [0.72, 1.0, 1.48][i]
		v.sample_probe(t)
		var center: Vector3 = v.rounds[i].position
		v.sample_probe(t + 0.04)
		var step: Vector3 = v.rounds[i].position - center
		var speed := step.x / 0.04
		check(absf(center.x) < 0.00001 and is_zero_approx(step.y) and is_zero_approx(step.z), "probe parallel %s" % i)
		check(absf(speed - [16.0, 5.0, 5.0][i]) < 0.0001, "probe world speed %s" % i)
		probe_report.append({"asset": v.rounds[i].scene_file_path, "pass_t": t, "at_x_zero": xyz(center), "speed": speed})
	report["projectile_passes"] = probe_report
	var node_count: int = v.find_children("*", "", true, false).size()
	for index in 3:
		press(v, KEY_B if index == 0 else KEY_T)
		v.sample_scan(1.88)
		check(v.state_index == 4 and v.scanning and not v.probing, "B05 critical independent clip")
		var aim: Vector3 = v.TARGETS[index]
		check(v.scan.locked_point.is_equal_approx(Vector2(aim.x, aim.z))
			and v.cleaner.position.distance_to(aim) > 2.0, "locked independently of moving CLEANER")
		check(v.scan.shots.all(func(shot): return shot.visible), "all 9 shots in flight")
	press(v, KEY_SPACE)
	var held: float = v.clip_time
	v._process(0.08)
	check(v.clip_time == held and not v.playing, "pause freezes sampled clip")
	press(v, KEY_ESCAPE)
	check(v.find_children("*", "", true, false).size() == node_count, "constant node count across switches")
	check(v.state_index == 0 and not v.scanning and not v.probing and not v.lineup and not v.ring.visible, "reset modes")
	check(v.scan.paths.all(func(p): return not p.visible and p.mesh == null), "clear warning meshes")
	check(v.scan.shots.all(func(s): return not s.visible), "retire all shots")
	check(v.boss.basis.is_equal_approx(Basis.IDENTITY) and v.boss.position == Vector3(0, 0, -2), "fixed body")
	press(v, KEY_F1)
	check(not v.get_node("Controls").visible, "hide external controls")
	v.free()
	await process_frame
	report["assertions"] = tests
	report["failures"] = failures
	print("P2E2_STAGE ", tests, " assertions, ", failures.size(), " failures: ", failures)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if file == null:
			quit(2)
			return
		file.store_line(JSON.stringify(report, "  "))
		file.close()
	quit(0 if failures.is_empty() else 1)
