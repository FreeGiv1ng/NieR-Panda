extends SceneTree

const Demo := preload("res://scenes/visual_tests/p2_d/cleaner_demo.gd")
const EPS := 0.00002
var failures: Array[String] = []
var results := {}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
		push_error(description)


func vector_values(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func clean_parts(demo) -> bool:
	for part in demo.parts:
		if not part.visible or part.material_override != null or not part.transform.is_equal_approx(Transform3D.IDENTITY):
			return false
	return true


func run() -> void:
	var demo := Demo.new()
	var other := Demo.new()
	root.add_child(demo)
	root.add_child(other)
	check(demo.parts.size() == 6 and clean_parts(demo), "six original parts")
	var baseline := demo.get_child_count()
	var dash_runs := []
	var max_drift := 0.0
	for variant in 6:
		demo.reset_demo(Vector3(-2, 0, 1))
		demo.prepare_dash(variant)
		var start := demo.craft.position
		var start_basis := demo.craft.basis
		var heading: Vector3 = [Vector3.FORWARD, Vector3.RIGHT, Vector3(0.8,0,-0.6), Vector3.LEFT, Vector3.BACK, Vector3(0.6,0,0.8)][variant]
		var cap := 1.18 if variant == 4 else 3.6
		check(demo.begin_dash(variant), "dash starts")
		var samples := []
		var max_wall_z := -INF
		var prev_ms := 0
		for ms in [9,18,36,72,90,120,144,162,179,180]:
			demo.advance((ms - prev_ms) / 1000.0)
			prev_ms = ms
			var expected: Vector3 = start + heading * minf(ms * 0.020, cap)
			var core_center := demo.core.global_position - Vector3.UP * 0.12
			var drift := core_center.distance_to(expected)
			max_drift = maxf(max_drift, drift)
			check(drift < EPS and demo.craft.position.distance_to(expected) < EPS, "core/reference path at %s ms" % ms)
			check(start_basis.is_equal_approx(demo.craft.basis), "yaw preserved")
			if ms < 180:
				check(demo.active_effects() == 1 and demo.core.is_visible_in_tree(), "core visible during dash")
				check(clean_parts(other), "other instance unaffected")
				if variant == 4:
					var stream = demo.streams[0]
					for i in stream.multimesh.visible_instance_count:
						var tr: Transform3D = stream.multimesh.get_instance_transform(i)
						var center := stream.to_global(tr.origin) as Vector3
						max_wall_z = maxf(max_wall_z, center.z)
			samples.append({"ms":ms, "reference_root":vector_values(demo.craft.position),
				"core_ground_projection":vector_values(core_center), "core_visible":demo.core.is_visible_in_tree()})
		if variant == 4:
			check(max_wall_z <= 7.98 + EPS and max_wall_z > 6.8, "wall-truncated chip path")
		check(clean_parts(demo) and not demo.core.visible and demo.configured_particles() == 0
			and demo.active_effects() == 0 and demo.get_child_count() == baseline, "full recovery at 180ms")
		dash_runs.append({"variant":variant, "direction":vector_values(heading), "distance":cap,
			"max_wall_chip_center_z":max_wall_z if variant == 4 else null, "samples":samples})
	results["dash_runs"] = dash_runs
	results["max_core_projection_error_cells"] = max_drift
	demo.reset_demo()
	demo.begin_dash(1)
	demo.advance(0.18)
	var first_end := demo.craft.position
	check(demo.begin_dash(5) and first_end.distance_to(demo.dash_origin) < EPS, "consecutive independent event")
	demo.advance(0.18)
	results["consecutive_endpoints"] = [vector_values(first_end), vector_values(demo.craft.position)]
	for i in 100:
		demo.reset_demo()
		demo.set_basic(i % 2 == 0)
		demo.begin_dash(i % 4)
		demo.advance(0.09)
		check(demo.configured_particles() == (20 if demo.basic else 44), "configured extraction count")
		demo.advance(0.09 if i % 3 == 0 else 0.0)
		demo.reset_demo()
		check(demo.get_child_count() == baseline and clean_parts(demo) and demo.configured_particles() == 0, "repeated cancel/end")
	results["dash_recovery_cycles"] = 100
	var ignored := []
	for event in [&"manual_retry", &"guard_node_destroyed", &"damage", &"dash_end"]:
		check(not demo.simulate_event(event) and demo.simulated_alive and demo.death_events == 0,
			"ignored death trigger: " + event)
		ignored.append(event)
	check(demo.begin_death() and not demo.simulated_alive and not demo.control_ready, "immediate simulated death")
	demo.advance(0.36)
	check(not demo.parts[2].transform.is_equal_approx(Transform3D.IDENTITY)
		and not demo.core.visible and not demo.begin_death(), "death split / duplicate event")
	demo.advance(0.36)
	demo.advance(4.0)
	check(demo.state == Demo.State.DEAD and not demo.craft.visible and not demo.begin_dash()
		and not demo.begin_region() and demo.configured_particles() == 0, "death persists at empty site")
	results["death"] = {"seconds":0.72, "observed_empty_hold_s":4.0, "suppressed_events":ignored,
		"death_play_count":demo.death_events}
	demo.reset_demo()
	check(clean_parts(demo) and demo.craft.visible and demo.simulated_alive, "manual death reset")
	demo.begin_region(Vector3(3, 0, -4))
	demo.advance(0.45)
	demo.advance(2.0)
	check(demo.state == Demo.State.AWAIT_SWITCH and not demo.control_ready and demo.craft.position == Vector3.ZERO,
		"departed; waiting for switch event")
	check(demo.region_arrive() and not demo.region_ready(), "switch event / early ready")
	demo.advance(0.55)
	demo.advance(3.0)
	check(demo.craft.position == Vector3(3,0,-4) and clean_parts(demo) and not demo.control_ready, "await external ready")
	check(demo.region_ready() and demo.control_ready, "ready event restores simulated control")
	results["region"] = {"depart_s":0.45,"wait_switch_test_s":2,"arrive_s":0.55,"wait_ready_test_s":3}
	check(demo.get_child_count() == baseline, "final streams released")
	results["engine"] = Engine.get_version_info().string
	results["direct_children_before_after"] = [baseline, demo.get_child_count()]
	results["failures"] = failures
	if OS.get_cmdline_user_args().size() == 1:
		var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(results,"  ") + "\n")
		else:
			check(false, "cannot write report")
	demo.free()
	other.free()
	print("P2-D CLEANER checks failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
