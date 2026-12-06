extends "res://tools/p3_b/native_probe.gd"
## Reuse the P3-B HWND/viewport sampler and observe actual paid shot events.
var wired_generation := -1
var pays := 0
var emitted: Array = []

func test_permit(_time: float) -> bool:
	pays += 1
	return true

func watch(event: Dictionary) -> void:
	if event.type == "shot" and event.kind == "player":
		emitted.append({"id": event.id, "time": event.time, "generation": wired_generation})

func sample() -> Dictionary:
	var row := super()
	if wired_generation != main.session.generation:
		row["default_permit_empty"] = not main.session.shot_permit.is_valid()
		wired_generation = main.session.generation
		main.session.shot_permit = test_permit
		main.session.combat.resolved.connect(watch)
	row["payments"] = pays
	row["player_shots"] = emitted.size()
	row["emitted"] = emitted.duplicate()
	row["live_shots"] = main.session.combat.shots.size()
	return row
