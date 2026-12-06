extends "res://tools/p3_f/native_probe.gd"

func entry_scene() -> String:
	return "res://tools/p3_g/lab.tscn"

func bind_session() -> void:
	super()
	if not main.mode_changed.is_connected(bind_session):
		main.mode_changed.connect(bind_session)

func sample() -> Dictionary:
	var s = main.session
	var row := {}
	if main.mode == 4:
		row = super()
	else:
		var p: Node = s.room.get_node("Cleaner")
		row = {"client":vector2(root.size),"focus":root.has_focus(),"room":str(s.card),
			"position":vector3(p.position),"aim":vector3(p.aim_direction),"velocity":vector3(p.motion_velocity),
			"pointer_valid":p.pointer_valid,"primary_held":p.primary_held,"actions":counts,
			"clock":s.logic_seconds,"hp":s.combat.hp,"energy":s.resources.energy,"generation":s.generation}
	row.merge({"mode":main.mode,"live":s.combat.shots.size(),"targets":s.combat.targets.size(),
		"blocking":is_instance_valid(s.infection_view.blocker),"core":is_instance_valid(main.core)})
	return row
