extends "res://tools/p4_d/window_sampler.gd"

var guard_rows := []

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_instance_valid(_game) or not _game.session.active() or _last_card!="R5" or _screens: return
	var s = _game.session
	var enemy := 0
	for shot: Dictionary in s.combat.shots.values():
		if shot.faction=="enemy": enemy += 1
	guard_rows.append([_tick,_last_state,s.mission.integrity,s.combat.hp,s.resources.energy,enemy,
		s.combat.shots.size()-enemy,s.combat.last_checks,s.combat.last_step_usec,s.last_enemy_view_usec])

func _drawn() -> void:
	if _screens and is_instance_valid(_game) and _game.session.active() and _last_card=="R5":
		var s = _game.session
		var key := "R5-" + _last_state
		if _last_state=="battle":
			if s.mission.integrity<6: key = "R5-node-damage"
			elif s.logic_seconds>s.mission.deadline-8: key = "R5-last-wave"
			elif s.logic_seconds>s.mission.deadline-20: key = "R5-second-wave"
			elif s.combat.shots.size()>1: key = "R5-crossfire"
		if not _images.has(key): _images[key] = get_viewport().get_texture().get_image().save_png(_folder.path_join(key+".png"))
	elif _screens and _last_card=="LINK-05" and not _images.has("LINK-05"):
		_images["LINK-05"] = get_viewport().get_texture().get_image().save_png(_folder.path_join("LINK-05.png"))
	else:
		super._drawn()

func finish() -> void:
	super.finish()
	if not _screens: _csv("r5-load.csv","route_tick,phase,integrity,hp,energy,enemy_shots,white_shots,collision_checks,combat_us,enemy_view_us",guard_rows)
