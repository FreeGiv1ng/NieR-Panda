extends "res://scenes/visual_tests/p2_f/visual_capture.gd"

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	raw = args[1]
	panel = Scene.instantiate()
	root.add_child(panel)
	await process_frame
	panel.set_load_level(3)
	panel.set_paused(true)
	await movie("XL-reference",0,120)
	panel.set_white_probe()
	panel.set_paused(true)
	var clips := {}
	for k in 2:
		var tr: Dictionary = panel.flights.tracks[k]
		var actor: Node3D = tr.actor
		var seq := []
		actor.get_node("Halo").hide()
		actor.get_node("Trail").hide()
		for i in 46:
			panel.sample_at(i/60.0)
			if not actor.visible:
				continue
			var xy: Vector2 = panel.view.room.camera.unproject_position(actor.global_position)
			var roi := Rect2i(Vector2i(xy)-Vector2i(36,36),Vector2i(72,72))
			var on := (await image()).get_region(roi)
			actor.hide()
			var off := (await image()).get_region(roi)
			var hits := 0
			for y in 72:
				for x in 72:
					var c := on.get_pixel(x,y)
					var d := off.get_pixel(x,y)
					if maxf(absf(c.r-d.r),maxf(absf(c.g-d.g),absf(c.b-d.b)))>=4.0/255:
						hits += 1
			seq.append([i,[actor.position.x,actor.position.y,actor.position.z],vec(xy),hits])
			if i in [10,20,22,23,24,25]:
				on.save_png(out.path_join("%s-%02d-on.png"%[tr.emitter,i]))
				off.save_png(out.path_join("%s-%02d-off.png"%[tr.emitter,i]))
		actor.get_node("Halo").show()
		actor.get_node("Trail").show()
		clips[tr.emitter] = seq
	panel.sample_at(22.0/60.0)
	await still("white-guardian-wall")
	data["white_probes"] = clips
	data["check_failures"] = failures
	var file := FileAccess.open(out.path_join("supplement.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(data))
	file.close()
	panel.free()
	await process_frame
	quit(int(not failures.is_empty()))
