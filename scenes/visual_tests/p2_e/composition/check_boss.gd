extends SceneTree

const Cards := preload("res://scenes/visual_tests/p2_e/composition/cards.gd")
const Space := preload("res://scenes/visual_tests/p2_e/composition/space.gd")
const BossEvents := preload("res://scenes/visual_tests/p2_e/composition/boss_events.gd")
const Diagnostics := preload("res://scenes/visual_tests/p2_e/composition/diagnostics.gd")
var report := {"checks": 0, "failures": [], "poses": [], "third_phase": [], "probes": {}}

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, label: String) -> void:
	report.checks += 1
	if not condition:
		report.failures.append(label)
		push_error(label)

func shown(nodes: Array) -> int:
	return nodes.filter(func(n): return n.is_visible_in_tree()).size()

func make_space(id: String) -> Space:
	var room := Cards.make_room(id)
	root.add_child(room)
	var space := Space.new()
	room.add_child(space)
	space.configure(id)
	return space

func run() -> void:
	var space := make_space("B")
	var events := BossEvents.new()
	space.room.add_child(events)
	events.configure("B", space)
	var native_camera: Transform3D = space.room.camera.transform
	var limit := Vector2(14.5,12.5) - Vector2.ONE * 0.4425
	var lock_point := Vector2(7.5,6.5)
	var direction := Vector2(0,-2).direction_to(lock_point)
	var across := Vector2(direction.y,-direction.x)
	var lead: float = events.boss.get_node("Reference/LaunchPlane").get_meta("preview_muzzle_lead")
	expect(events.boss.position == Vector3(0,0,-2) and events.player.position == Vector3(0,0,10), "official opening actors")
	expect(space.regions.size() == 2 and space.ground.data.A.remaining.size() == 29 and space.ground.data.B.remaining.size() == 29, "both I-29 zones")
	for i in 5:
		var time: float = [0.30,1.10,1.82,2.85,3.37][i]
		events.sample_at(time)
		expect(events.boss.visual_state == i, "external pose %s" % i)
		expect(events.boss.get_node("ProtectionGrid").visible == (i in [1,2]), "white shield only in protected poses")
		expect(events.source.visible == (i == 2), "source lifetime")
		expect(events.peripheral.visible == (i in [2,3]), "G1 peripheral deployment")
		expect((events.transfer.multimesh.visible_instance_count > 0) == (i == 2), "actual airborne chips with a source")
		expect(shown(events.ring) == (20 if i == 0 else 0), "only Phase I comparison ring")
		if i == 2:
			expect(events.source.position == Vector3(-8,0,-4), "primary protection core point")
			expect(events.transfer.global_position.is_equal_approx(events.source.global_position + Vector3.UP * 0.43), "live source endpoint")
		report.poses.append({"t":time, "model_state":i, "core":events.source.visible, "peripheral":events.peripheral.visible,
			"transfer_chips":events.transfer.multimesh.visible_instance_count, "ring_count":shown(events.ring)})
	var fixed_count := get_node_count()
	for sample in [[3.37,0,0],[3.50,3,0],[3.78,3,0],[4.70,3,3],[4.86,3,6],[4.91,3,6],[5.02,0,9]]:
		var time: float = sample[0]
		events.sample_at(time)
		expect(shown(events.scan.paths) == sample[1] and shown(events.scan.shots) == sample[2], "B05 visible lines and physical shots at %s" % time)
		var expected := {}
		for volley in 10:
			var birth := 0.8 + 0.3 * volley
			var phase_t := time - 3.2 + 5.5
			for arm in 4:
				var theta := deg_to_rad(45 * (birth - 0.8) + arm * 90.0)
				var p := Vector2(0,-2) + Vector2(-sin(theta),cos(theta)) * (lead + (phase_t - birth) * 5.0)
				if absf(p.x) <= limit.x and absf(p.y) <= limit.y:
					expected["%d.%d" % [volley,arm]] = p
		var visible_remnants := 0
		for remnant: Dictionary in events.remnants:
			if remnant.shot.visible:
				visible_remnants += 1
				var pair := "%d.%d" % [roundi((remnant.birth-0.8)/0.3),remnant.arm]
				var p: Vector3 = remnant.shot.position
				expect(expected.has(pair) and expected[pair].distance_to(Vector2(p.x,p.z)) < 0.001, "phase III remnant path %s" % pair)
				var name: String = "y.tscn" if int(remnant.arm) % 2 == 0 else "n.tscn"
				expect(remnant.shot.scene_file_path.ends_with("/" + name), "YNYN per arm")
		expect(visible_remnants == expected.size(), "all and only surviving B03 remnants at %s" % time)
		for index in events.scan.shots.size():
			var shot: Node3D = events.scan.shots[index]
			if shot.visible:
				var lane := index % 3
				var volley := floori(index / 3.0)
				var predicted := Vector2(0,-2) + across * (lane - 1) * 1.8 + direction * (lead + (time - 4.70 - 0.16 * volley) * 10.0)
				expect(predicted.distance_to(Vector2(shot.position.x,shot.position.z)) < 0.001, "real B05 projectile center on locked line")
				expect(is_equal_approx(shot.get_node("Body").mesh.get_aabb().size.x, 0.885), "real enemy sphere diameter")
		if events.scan.locked:
			expect(events.scan.locked_point.is_equal_approx(lock_point), "sampled locked target independent of later motion")
		report.third_phase.append({"t":time,"phase_time":time - 3.2 + 5.5,"B03_shots":visible_remnants,
			"B05_warnings":shown(events.scan.paths),"B05_shots":shown(events.scan.shots),"white":events.white.visible})
	for cycle in 8:
		for t: float in [5.08,3.71,1.82,3.37,4.91,0.0]:
			events.sample_at(t)
		expect(not events.scan.locked and shown(events.scan.paths) == 0 and shown(events.scan.shots) == 0, "reset releases scan tracks")
		expect(get_node_count() == fixed_count and native_camera.is_equal_approx(space.room.camera.transform), "no nodes or camera drift on replay")
	space.room.free()
	for key: String in Cards.KEYS:
		space = make_space(key)
		var diag := Diagnostics.new()
		space.room.add_child(diag)
		diag.configure(key, space)
		var initial := space.cleaner.position
		var room_camera: Transform3D = space.room.camera.transform
		var records := []
		for index in 3:
			diag.set_probe(index)
			var record := diag.get_record()
			records.append(record)
			expect(record.index == index and diag.target_node.is_visible_in_tree(), key + " has observable probe")
			expect(space.room.camera.transform.is_equal_approx(room_camera), key + " diagnostic retains camera")
		diag.set_probe(0)
		expect(space.cleaner.position.is_equal_approx(initial), key + " returns to exact player placement")
		for node in diag.samples.values():
			expect(not node.visible, key + " removes artificial probe")
		report.probes[key] = records
		space.room.free()
	report["scope"] = "Visual preset, reference stands and intentional overlaps. Native camera and actual shared meshes. Navigation, combat and fairness remain open."
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if file == null:
			push_error("Cannot write requested JSON")
			quit(1)
			return
		file.store_line(JSON.stringify(report, "  "))
		file.close()
	print("E5 Boss and visibility fixtures: ", report.checks, " checks, ", report.failures.size(), " failures")
	quit(0 if report.failures.is_empty() else 1)
