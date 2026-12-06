extends SceneTree

const MAIN := preload("res://main.tscn")
const STEP := 1.0 / 60.0
var session
var player
var report := {"checks": [], "events": [], "permits": [], "wall_path": [], "failures": []}
var births: Array[Dictionary] = []
var grants := false
var target := Vector3(6, 0, 6)


func _initialize() -> void:
	run.call_deferred()


func observe(event: Dictionary) -> void:
	report.events.append(event)
	if event.type == "shot" and event.kind == "player":
		births.append(event)


func pay(now: float) -> bool:
	report.permits.append({"time": now, "paid": grants})
	return grants


func check(label: String, ok: bool) -> void:
	report.checks.append({"check": label, "passed": ok})
	if not ok:
		report.failures.append(label)


func tick(move := Vector2.ZERO, down := false, inside := true) -> void:
	var pixel: Vector2 = session.room.camera.unproject_position(target)
	player.set_replay_input(move, pixel, inside, down)
	await physics_frame


func boundary_encounters() -> void:
	for scenario: String in ["pay_at_boundary", "damager_registered_before", "damager_registered_after"]:
		session.reset_for_test()
		player = session.room.get_node("Cleaner")
		player.set_replay_enabled(true)
		session.shot_permit = pay
		session.combat.resolved.connect(observe)
		var event_start: int = report.events.size()
		var permit_start: int = report.permits.size()
		var pos: Vector3 = player.global_position
		target = pos + Vector3.RIGHT * 4.0
		var base: float = session.logic_seconds
		var edge := base + STEP
		# Visible Y becomes tangent to the hurt disc at the shared step boundary.
		# The next legal right-facing muzzle already overlaps that same Y.
		var y_id: int = session.combat.spawn_shot("y", pos + Vector3(0.7425+5*STEP, 0.58, 0),
				Vector3.LEFT, base)
		var n_origin := pos + Vector3(0.35, 0.58, 0)
		if scenario == "damager_registered_before":
			session.combat.spawn_shot("n", n_origin, Vector3.RIGHT, edge, 5, 3)
		await tick(Vector2.ZERO, false)
		if scenario == "damager_registered_after":
			session.combat.spawn_shot("n", n_origin, Vector3.RIGHT, edge, 5, 3)
		await tick(Vector2.ZERO, scenario == "pay_at_boundary")
		var events: Array = report.events.slice(event_start)
		var damage := events.filter(func(e):return e.type == "damage")
		if scenario == "pay_at_boundary":
			var cancel := events.filter(func(e):return e.type == "cancel")
			check(scenario + " same-time grant cancels Y before boundary hurt",
					session.combat.hp == 5 and damage.is_empty() and cancel.size() == 1
					and cancel[0].other == y_id and absf(cancel[0].time-edge) <= 1e-7
					and report.permits.size() == permit_start+1)
		else:
			check(scenario + " boundary damage takes maximum once",
					session.combat.hp == 2 and damage.size() == 1 and damage[0].amount == 3
					and damage[0].sources.size() == 2 and absf(damage[0].time-edge) <= 1e-7)
		report.get_or_add("boundary_encounters", []).append({"scenario":scenario,
			"begin":base, "boundary":edge, "events":events, "hp":session.combat.hp})


func run() -> void:
	var main := MAIN.instantiate()
	root.add_child(main)
	session = main.session
	player = session.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	session.combat.resolved.connect(observe)
	await physics_frame
	await tick(Vector2.ZERO, true)
	check("F5 legal held input buys one projectile from shared energy", player.primary_held
			and not session.shot_permit.is_valid() and births.size() == 1 and session.resources.energy < 100)
	session.reset_for_test()
	births.clear()
	player = session.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	session.combat.resolved.connect(observe)
	session.shot_permit = pay
	await tick(Vector2.ZERO, true)
	check("eligible hold invokes exactly one refused payment", report.permits.size() == 1 and births.is_empty())
	await tick()
	grants = true
	await tick()
	check("released request cannot spend on later credit", report.permits.size() == 1 and births.is_empty())
	target = Vector3(-8, 0, 6)
	var first_pose: Vector3 = player.global_position
	var expected := (target - first_pose).normalized()
	var expected_muzzle := first_pose + expected * 0.505 + Vector3.UP * 0.58
	var visual_direction: Vector3 = -player.get_node("Model").global_basis.z
	await tick(Vector2.RIGHT, true)
	check("shot uses logical yaw and muzzle XZ on first turn", births.size() == 1
			and births[0].position.distance_to(expected_muzzle) < 0.0001
			and births[0].direction.distance_to(expected) < 0.0001 and visual_direction.dot(expected) < 0.9)
	for i in 9:
		await tick(Vector2.ZERO, i % 2 == 1)
	check("rapid edges during cooldown cannot buy extra shots", births.size() == 1 and report.permits.size() == 2)
	for i in 24:
		await tick(Vector2.ZERO, true)
	var paid := 0
	for row in report.permits:
		paid += int(row.paid)
	var cadence_ok := births.size() >= 3
	for i in range(1, births.size()):
		var interval: float = births[i].time - births[i-1].time
		cadence_ok = cadence_ok and interval >= 0.16 - 1e-10 and interval <= 0.16 + STEP + 1e-10
	check("held cadence covers at least three grants and one payment per birth", cadence_ok and births.size() == paid)
	var before := births.size()
	for i in 15:
		await tick(Vector2.ZERO, true, false)
	for i in 12:
		await tick(Vector2.ZERO, true)
	check("black bar invalidation requires a fresh press after return", births.size() == before)
	await tick()
	await tick(Vector2.ZERO, true)
	check("fresh valid press restores a single shot", births.size() == before + 1)

	var bent := false
	for i in 170:
		await tick(Vector2(1,-1))
		for n in range(1, player.motion_path.size()):
			var a: Dictionary = player.motion_path[n-1]
			var b: Dictionary = player.motion_path[n]
			var va: Vector3 = a.to - a.from
			var vb: Vector3 = b.to - b.from
			if va.cross(vb).length() > 0.00001:
				bent = true
				report.wall_path.append(player.motion_path.duplicate(true))
	check("diagonal wall contact keeps its two timed legs", bent)
	target = Vector3(10.45, 0, player.global_position.z)
	await tick(Vector2.ZERO, true)
	var wall_birth: Dictionary = births.back()
	var near_wall := false
	for event in report.events:
		if event.type == "exit" and event.id == wall_birth.id:
			near_wall = absf(event.time - wall_birth.time) <= 1e-7 and event.reason == "wall"
	check("legal near-wall muzzle overlap exits at actual birth time", near_wall)

	var previous: WeakRef = weakref(session.combat)
	var previous_player: WeakRef = weakref(player)
	check("reset restores fresh generation", session.reset_for_test())
	player = session.room.get_node("Cleaner")
	check("old combat/player released and permits removed", previous.get_ref() == null
			and previous_player.get_ref() == null and not session.shot_permit.is_valid()
			and session.combat.shots.is_empty() and session.combat.hp == 5 and not player.primary_held)
	session.combat.resolved.connect(observe)
	player.set_replay_enabled(true)
	var p: Vector3 = player.global_position
	var clock: float = session.logic_seconds
	# Independent encounter: 20 * t + (0.8 * t) closes the initial free gap.
	var gap := 0.15
	session.combat.spawn_shot("n", p + Vector3(0.4425 + 0.30 + gap, 0.58, 0),
			Vector3.LEFT, clock, 20, 5)
	await tick(Vector2.RIGHT)
	var toi := gap / 20.8
	check("lethal mid-step contact stops clock and movement at analytic impact", session.combat.failed
			and absf(session.logic_seconds-clock-toi) < 2e-6
			and absf(player.global_position.x-p.x-0.8*toi) < 0.00001 and not player.pointer_valid)
	session.shot_permit = pay
	var stopped: Vector3 = player.global_position
	before = births.size()
	for i in 15:
		await tick(Vector2.RIGHT, true)
	check("defeat rejects subsequent input, grants and simulation", births.size() == before
			and player.global_position == stopped and session.combat.hp == 0 and session.combat.shots.is_empty())
	await boundary_encounters()
	main.free()
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_string(JSON.stringify(report, "  ", true, true) + "\n")
	out.close()
	print("SESSION_FIRE ", report.checks.size(), " checks, failures=", report.failures)
	quit(0 if report.failures.is_empty() else 1)
