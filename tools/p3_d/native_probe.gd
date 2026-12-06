extends "res://tools/p3_b/native_probe.gd"

var generation := -1
var rows: Array = []
var actions := {"shot":0, "dash":0, "pulse":0}

func on_record(row: Dictionary) -> void:
	if row.kind in actions:
		rows.append(row.duplicate())
		if row.accepted:
			actions[row.kind] += 1

func sample() -> Dictionary:
	var state := super()
	if generation != main.session.generation:
		generation = main.session.generation
		rows.clear()
		actions = {"shot":0,"dash":0,"pulse":0}
		main.session.resources.recorded.connect(on_record)
	state["clock"] = main.session.logic_seconds
	state["balance"] = main.session.resources.energy
	state["dash_until"] = player.dash_until
	state["actions"] = actions.duplicate()
	state["requests"] = rows.duplicate()
	return state

