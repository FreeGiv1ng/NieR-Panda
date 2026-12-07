extends "res://tools/p4_e/route.gd"

# P4-E stops at LINK-05. Exercise the actual candidate builder and store
# on the F5 route's live state, before a production CP-03 button exists.
func next_boundary() -> bool:
	if not await walk(Vector2(-2,-28.5)) or not await walk(Vector2(0,-29.25)) or not await walk(Vector2(0,-32)):
		return false
	var old: Dictionary = flow.slot_info()
	var world: Dictionary = s.grid.snapshot()
	world.checkpoints["CP-03"] = "active"
	var candidate: Dictionary = flow._snapshot("CP-03",flow._after("CP-03"),100.0,world,false)
	var result: Dictionary = flow.store.write_slot(candidate,old.fingerprint)
	var evidence := {"start":entered_at,"terminal":flow._missions.R5.terminal_at,
		"elapsed":flow._missions.R5.terminal_at-entered_at,"raw":flow._missions.R5,
		"on_disk_candidate":candidate,"write":result,"prior_generation":old.generation,
		"prior_fingerprint":old.fingerprint,"disk_unchanged":flow.slot_info()==old}
	var file := FileAccess.open(folder.path_join("clock.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(encode(evidence),"  ",true,true))
	file.close()
	return check("record actual CP-03 store outcome",s.card==&"LINK-05" and old.snapshot.checkpoint=="CP-02",where())
