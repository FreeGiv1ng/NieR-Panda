extends "res://tools/p4_f/window_sampler.gd"

func _drawn() -> void:
	if _screens and is_instance_valid(_game) and _game.session.active() and _last_card in ["R5","R5-S"]:
		var s = _game.session
		var key := _last_card + "-" + _last_state
		if _last_state == "battle":
			key += "-wave-" + str(s.mission.wave_index)
			if not s.deployment or s.deployment.actors.is_empty(): return
		elif _last_card == "R5-S" and _last_state == "clear":
			key += "-" + s.grid.function_state("Capacity")
		if not _images.has(key):
			_images[key] = get_viewport().get_texture().get_image().save_png(_folder.path_join(key+".png"))
	else:
		super._drawn()
