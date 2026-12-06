extends SceneTree

# Replay is sampled immediately before each real physics tick. This harness only supplies input.
const MAIN := preload("res://main.tscn")
const RoomSpec := preload("res://scripts/world/room_spec.gd")
const EPS := 0.002
const STEP := 1.0 / 60.0
const MID := Vector2(960, 540)
const SIZE := {"T1": Vector2(15, 13), "R1": Vector2(21, 17), "R3": Vector2(25, 21), "B": Vector2(29, 25)}

var session
var player
var report := {"assertions": [], "projections": [], "contacts": [], "failures": []}
var trace: FileAccess
var step := 0
var label := ""
var card := ""
var folder := ""
var safe := true
var height_ok := true


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	report.assertions.append({"case": label, "check": description, "passed": ok, "step": step})
	if not ok:
		report.failures.append(label + " / " + description)


func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(folder + "/trace.csv", FileAccess.WRITE)
	trace.store_line("case,card,step,time_s,input_x,input_z,pointer_x,pointer_y,inside,down,x,y,z,real_vx,real_vz,aim_x,aim_z,model_yaw,valid,held,slides")
	var main := MAIN.instantiate()
	root.add_child(main)
	session = main.get_node("Session")
	await physics_frame
	var first_frame := Engine.get_process_frames()
	room("R1")
	await controls()
	await projections()
	for name: String in SIZE:
		room(name)
		await boundary_course()
	for speed: float in [20.0, 120.0]:
		for angle: float in [0.0, 25.0, -40.0]:
			room("R1")
			await thin_wall(speed, angle)
	label = "all"
	check(height_ok, "Every recorded controller step stays on Y=0")
	report.display_frames = Engine.get_process_frames() - first_frame
	report.physics_hz = Engine.physics_ticks_per_second
	report.steps = step
	report.engine = Engine.get_version_info().string
	trace.close()
	main.free()
	var output := FileAccess.open(folder + "/results.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "  ", true, true) + "\n")
	output.close()
	print("P3B motion: ", step, " physics steps, ", report.assertions.size(), " assertions; failures=", report.failures)
	quit(0 if report.failures.is_empty() else 1)


func room(name: String) -> void:
	session.stop()
	var spec := RoomSpec.new()
	spec.card = name
	session.start(spec, 123)
	card = name
	player = session.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	safe = true


func tick(direction: Vector2, pointer := MID, inside := true, down := false) -> void:
	player.set_replay_input(direction, pointer, inside, down)
	await physics_frame
	step += 1
	var p: Vector3 = player.global_position
	var v: Vector3 = player.motion_velocity
	var aim: Vector3 = player.aim_direction
	var limit: Vector2 = SIZE[card] * 0.5 - Vector2.ONE * player.movement_radius
	safe = safe and absf(p.x) <= limit.x + EPS and absf(p.z) <= limit.y + EPS
	height_ok = height_ok and absf(p.y) < EPS
	trace.store_csv_line(PackedStringArray([label, card, str(step), "%.9f" % (step * STEP),
		str(direction.x), str(direction.y), str(pointer.x), str(pointer.y), str(int(inside)), str(int(down)),
		"%.9f" % p.x, "%.9f" % p.y, "%.9f" % p.z, "%.9f" % v.x, "%.9f" % v.z,
		"%.9f" % aim.x, "%.9f" % aim.z, "%.9f" % player.get_node("Model").rotation.y,
		str(int(player.pointer_valid)), str(int(player.primary_held)), str(player.contacts.size())]))


func hold(direction: Vector2, steps: int, pointer := MID) -> void:
	for index in steps:
		await tick(direction, pointer)


func controls() -> void:
	var dirs := [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT,
		Vector2(-1,-1), Vector2(1,1), Vector2(1,-1), Vector2(-1,1)]
	for direction: Vector2 in dirs:
		room("R1")
		label = "direction_%d_%d" % [direction.x, direction.y]
		var norm := direction.normalized()
		var expected := Vector3(norm.x, 0, norm.y)
		var curve_ok := true
		for index in 12:
			await tick(direction)
			curve_ok = curve_ok and player.motion_velocity.distance_to(expected * minf((index + 1) * 48 * STEP, 7.5)) < EPS
		check(curve_ok, "Acceleration curve follows 48 units/s2 to 7.5 units/s")
		check(player.move_direction.distance_to(expected) < EPS, "Input normalized in XZ")
		for index in 10:
			await tick(Vector2.ZERO)
			curve_ok = curve_ok and player.motion_velocity.distance_to(expected * maxf(0, 7.5 - (index + 1) * 56 * STEP)) < EPS
		check(curve_ok and player.motion_velocity.length() < EPS, "Release curve follows 56 units/s2 to rest")
	room("R1")
	label = "reverse"
	await hold(Vector2.RIGHT, 12)
	var smooth := true
	var prev := 7.5
	for index in 24:
		await tick(Vector2.LEFT)
		var vx: float = player.motion_velocity.x
		smooth = smooth and vx <= prev + EPS and absf(vx - prev) <= 56 * STEP + EPS
		prev = vx
	check(smooth and absf(prev + 7.5) < EPS, "Continuous reversal bounded at each tick and reaches opposite full speed")
	label = "independent"
	var target := Vector3(-6, 0, -4)
	var mouse := expected_pixel(target)
	var first: Vector3
	for index in 35:
		await tick(Vector2.RIGHT, mouse)
		var expected: Vector3 = (target - player.global_position).normalized()
		check(player.aim_direction.distance_to(expected) < EPS, "Stationary mouse uses current post-motion position")
		if index == 0:
			first = player.aim_direction
	check(first.distance_to(player.aim_direction) > 0.12 and player.motion_velocity.x > 7.49 and player.aim_direction.x < 0,
		"Opposite-side aim changes while travelling east at full speed")


# Closed-form projection from DEC-105/108; does not read the camera or call its projection APIs.
func expected_pixel(target: Vector3) -> Vector2:
	var c := cos(deg_to_rad(68))
	var s := sin(deg_to_rad(68))
	var depth: float = SIZE[card].y
	var eye := Vector3(0, 33.378619, 15.385837) * (depth + 4) / 21.0
	var v := target - eye
	var distance := -s * v.y - c * v.z
	return MID + Vector2(v.x, -(c * v.y - s * v.z)) * (540.0 / tan(deg_to_rad(34.5 * 0.5)) / distance)


func projections() -> void:
	for name: String in SIZE:
		room(name)
		label = "projection_" + card
		for index in 8:
			var angle := index * TAU / 8
			var direction := Vector3(cos(angle), 0, sin(angle))
			var target: Vector3 = player.global_position + direction * 2.5
			var mouse := expected_pixel(target)
			await tick(Vector2.ZERO, mouse, true, true)
			var logical: Vector3 = player.aim_direction
			var facing: Vector3 = -player.get_node("Model").global_basis.z
			check(player.pointer_valid and logical.distance_to(direction) < EPS, "Independent projection octant %d" % index)
			check(player.aim_point.distance_to(target) < EPS, "Floor intersection matches independent target %d" % index)
			if index == 0:
				check(facing.angle_to(logical) > 0.1, "Immediate aim changed before visible model finished turning")
			report.projections.append({"card": card, "world_target": vec(target), "actual_hit": vec(player.aim_point), "logical_pixel": [mouse.x, mouse.y],
				"expected": vec(direction), "actual": vec(logical), "visual_forward": vec(facing), "step": step})
		var last: Vector3 = player.aim_direction
		await tick(Vector2.ZERO, expected_pixel(player.global_position), true, true)
		check(not player.pointer_valid and not player.primary_held and player.aim_direction == last, "Logical center keeps last aim and disables click")
		for sample: Vector2 in [Vector2(-30, 20), Vector2(1920, 1080), Vector2(INF, INF)]:
			await tick(Vector2.ZERO, sample, true, true)
			check(not player.pointer_valid and not player.primary_held and player.aim_direction == last, "Invalid projection preserves direction and rejects held input")
		await tick(Vector2.ZERO, MID, false, true)
		check(not player.pointer_valid and player.aim_direction == last, "Outside event cannot update aim")
		var camera: Camera3D = session.room.get_node("Camera3D")
		var saved := camera.rotation
		camera.rotation = Vector3.ZERO
		await tick(Vector2.ZERO, MID)
		check(not player.pointer_valid and player.aim_direction == last, "Parallel center ray has no floor hit and keeps prior direction")
		camera.rotation = saved
		await tick(Vector2.ZERO, MID)
		check(player.pointer_valid and player.aim_direction != last, "Valid mouse restores projection")


func boundary_course() -> void:
	label = "closed_end_" + card
	var radius: float = player.movement_radius
	var lim: Vector2 = SIZE[card] * 0.5 - Vector2.ONE * radius
	var start_z: float = player.global_position.z
	# R3/T1/R1 face a closed north gate; B has its gate at the south end.
	var side := 1 if card == "B" else -1
	var ticks := ceili(absf(side * lim.y - start_z) / (7.5 * STEP)) + 24
	await hold(Vector2(0, side), ticks)
	check(absf(player.global_position.z - side * lim.y) < 0.015 and absf(player.motion_velocity.z) < 0.02, "Closed gate stops at inner face plus radius")
	record_contact()
	check(player.contacts.size() > 0 and player.contacts[0].get_collider().name == &"GateBarrier", "Physical contact reported on connected gate cells")
	# Press diagonally along this wall, crossing the gate-to-wall transition and successive unit seams.
	label = "seams_corner_" + card
	var mid_x: float = player.global_position.x
	await hold(Vector2(1, side), 45)
	check(player.global_position.x > mid_x + 2.0 and absf(player.global_position.z - side * lim.y) < 0.015, "Tangential motion crosses seams under sustained normal input")
	await hold(Vector2(1, side), ceili(lim.x / (5 * STEP)) + 60)
	check(absf(player.global_position.x - lim.x) < 0.015 and absf(player.global_position.z - side * lim.y) < 0.015, "Two-wall corner holds both coordinates")
	record_contact()
	if card == "R1":
		for direction: Vector2 in [Vector2(1,1), Vector2(-1,1), Vector2(-1,-1)]:
			label = "perimeter_%d_%d" % [direction.x, direction.y]
			await hold(direction, 310)
			var dest := direction * lim
			check(Vector2(player.position.x, player.position.z).distance_to(dest) < 0.025, "Continuous input reaches next corner without leaking through boundary")
			record_contact()
	label = "detach_" + card
	var before: Vector3 = player.global_position
	var away := Vector2(-signf(before.x), -signf(before.z))
	await hold(away, 22)
	check(player.motion_velocity.length() > 7.49 and player.position.distance_to(before) > 1.4, "Reversing off a wall recovers speed")
	check(safe, "All path centers remain within legal radius inset")


func record_contact() -> void:
	var hits := []
	for index in player.contacts.size():
		var hit: KinematicCollision3D = player.contacts[index]
		hits.append({"body": str(hit.get_collider().name), "normal": vec(hit.get_normal()), "point": vec(hit.get_position())})
	report.contacts.append({"case": label, "card": card, "step": step, "player": vec(player.position), "hits": hits})


func thin_wall(speed: float, angle: float) -> void:
	label = "thin_%d_%d" % [speed, angle]
	player.max_speed = speed
	player.acceleration = speed / STEP
	var wall := StaticBody3D.new()
	wall.name = "StressWall"
	wall.collision_layer = 1
	wall.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 1, 0.05)
	collider.shape = box
	wall.add_child(collider)
	wall.rotation.y = deg_to_rad(angle)
	wall.position = player.position + Vector3(0, 0.5, -3.1)
	session.room.add_child(wall)
	var normal: Vector3 = wall.transform.basis.z
	var min_distance := INF
	var first := false
	var free_displacement := 0.0
	for index in (18 if speed == 20 else 4):
		var prev: Vector3 = player.position
		await tick(Vector2.UP)
		min_distance = minf(min_distance, (player.position - wall.position).dot(normal))
		if not first:
			for j in player.contacts.size():
				if player.contacts[j].get_collider() == wall:
					first = true
					record_contact()
		if index == 0:
			free_displacement = player.position.distance_to(prev)
		if first:
			break
	check(first and min_distance >= player.movement_radius + 0.025 - 0.008, "Continuous approach hit 0.05-thick box on near face")
	check(absf(free_displacement - speed * STEP) < EPS, "Measured incoming step at prescribed speed")
	report.contacts.append({"case": label, "speed": speed, "dt": STEP, "box_size": vec(box.size),
		"box_center": vec(wall.position), "yaw_deg": angle, "min_signed_distance": min_distance,
		"first_step_distance": free_displacement, "step": step})


func vec(value: Vector3) -> Array:
	return [value.x, value.y, value.z]
