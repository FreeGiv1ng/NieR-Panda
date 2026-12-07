extends "res://tools/p4_e/window_sampler.gd"

var defense_rows := []


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _screens or _last_card!="R6" or not _game.session.active(): return
	var s = _game.session
	var enemy := 0
	var black := 0
	for shot: Dictionary in s.combat.shots.values():
		if shot.faction=="enemy":
			enemy += 1
			if shot.kind=="n": black += 1
	defense_rows.append([_tick,_last_state,s.combat.hp,enemy,black,s.combat.shots.size()-enemy,
		s.combat.last_checks,s.combat.last_step_usec,s.last_enemy_view_usec,
		s.deployment.room_count if s.deployment else 0,s.mission.required.size()])


func _drawn() -> void:
	if _screens and _game.session.active() and _last_card in ["R6","ACCESS","LINK-05"]:
		var key := _last_card+"-"+_last_state
		var s = _game.session
		if _last_card=="R6" and s.deployment and s.deployment.room_count>0: key += "-copies"
		if not _images.has(key):
			_images[key] = get_viewport().get_texture().get_image().save_png(_folder.path_join(key+".png"))
	else: super._drawn()


func finish() -> void:
	super.finish()
	if not _screens:
		_csv("r6-load.csv","tick,phase,hp,enemy_shots,n_shots,white_shots,collision_checks,combat_us,view_us,copies,required",defense_rows)
