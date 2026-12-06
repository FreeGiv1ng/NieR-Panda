extends SceneTree

# Drive production intake, payment, target poses, steps and retirement.
# Independent expectations are computed outside the engine by finite_height.py.
const PARTS := preload("res://scripts/combat/parts.gd")
const WORLD := preload("res://scripts/combat/combat_world.gd")
const MODEL := preload("res://assets/models/p2_c/block_shield.tscn")
const T := preload("res://scripts/combat/tuning.gd")
const SHOTS := preload("res://tools/p3_c/fixture_shots.gd")
const STEP := 1.0 / 60.0


func _initialize() -> void:
	capture.call_deferred()


func capture() -> void:
	var dest: String = OS.get_cmdline_user_args()[0]
	var specs: Array = JSON.parse_string(FileAccess.get_file_as_string(dest + "/cases.json"))
	var model := MODEL.instantiate()
	root.add_child(model)
	var shapes := PARTS.read_parts(model, T.SHOT_HEIGHT)
	var samples := []
	for c: Dictionary in specs:
		var world := WORLD.new()
		root.add_child(world)
		var events := []
		world.resolved.connect(func(event): events.append(event.duplicate(true)))
		world.add_parts_target("shield", shapes, pose(c, 0), 5)
		var p := Vector3(c.x, T.SHOT_HEIGHT, c.z)
		var f := Vector3(c.dx, 0.0, c.dz)
		var paid := [0]
		var id: int
		if c.speed == T.PLAYER_SPEED:
			var permit := func() -> bool:
				paid[0] += 1
				return true
			id = world.spawn_paid_player(p, f, 0.0, permit)
		else:
			id = SHOTS.player(world, p, f, 0.0, c.speed)
		for tick in 18:
			world.targets.shield.next_pose = pose(c, (tick + 1) * STEP)
			world.step(tick * STEP, STEP, [])
		samples.append({"case":c.name, "events":events, "id":id,
			"paid_count":paid[0], "hp":world.targets.shield.hp,
			"still_flying":world.shots.has(id)})
		world.free()
	model.free()
	var raw := FileAccess.open(dest + "/settlements.json", FileAccess.WRITE)
	raw.store_line(JSON.stringify(samples,"  ",true,true))
	raw.close()
	print("P3-C-Final finite-height real CombatWorld replays: ", samples.size())
	quit()


func pose(c: Dictionary, t: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, c.yaw + c.omega * t),
		Vector3(c.vx * t, 0, c.vz * t))
