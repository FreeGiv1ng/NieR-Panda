extends SceneTree
## One 60 Hz shot/target interval per query. Time excludes setup and file I/O.
const Parts := preload("res://scripts/combat/parts.gd")
const Model := preload("res://assets/models/p2_c/block_shield.tscn")
const SAMPLES := 256


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var model := Model.instantiate()
	root.add_child(model)
	var parts := Parts.read_parts(model, 0.58)
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if file == null or parts.size() != 2:
		quit(1)
		return
	file.store_line("motion,sample,start_x,start_z,delta_x,delta_z,yaw_start,yaw_end,translation_x,contacts,query_us")
	for motion: String in ["stationary", "turning"]:
		for i in range(-32, SAMPLES):
			var lane := posmod(i, 8)
			var start := Vector2(-0.83 + 0.05 * posmod(i / 8, 8), -0.49 + 0.13 * lane)
			var delta := Vector2.RIGHT * (16.0 / 60.0)
			var yaw := 0.015 if motion == "turning" else 0.0
			var dx := 0.01 if motion == "turning" else 0.0
			var pose := Transform3D(Basis(Vector3.UP, yaw), Vector3(dx, 0, 0))
			var before := Time.get_ticks_usec()
			var hits := Parts.contacts(parts, Transform3D.IDENTITY, pose, start, delta, Vector2.RIGHT)
			var elapsed := Time.get_ticks_usec() - before
			if i >= 0:
				file.store_csv_line(PackedStringArray([motion, i, start.x, start.y, delta.x, delta.y,
					0, yaw, dx, hits.size(), elapsed]))
	file.close()
	model.free()
	print("P3C N04-S query cost: ", 2 * SAMPLES, " samples")
	quit()
