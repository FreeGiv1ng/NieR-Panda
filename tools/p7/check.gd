extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var action := args[3]
	var ok := true
	var result := {"release":OS.has_feature("release"), "action":action}
	if action == "load":
		var files := FileAccess.get_file_as_string(out.path_join("load.txt")).split("\n", false)
		var failed := []
		for path in files:
			var item := ResourceLoader.load("res://" + path)
			if item == null or (item is AudioStream and item.get_length() <= 0) or (item is PackedScene and not item.can_instantiate()):
				failed.append(path)
		ok = not files.is_empty() and failed.is_empty()
		result.merge({"loaded":files.size(), "failed":failed, "userdata":OS.get_user_data_dir().get_file()})
	else:
		var game = load("res://scenes/game/campaign.tscn").instantiate()
		game.show_formal_software = true
		game.slot_directory = args[1]
		root.add_child(game)
		await process_frame
		var slot: Dictionary = game.flow.slot_info()
		var entries: Dictionary = game.desktop.entries
		if action == "completed":
			ok = slot.state == action and entries["继续游戏"].disabled and not entries["查看查杀报告"].disabled
			entries["查看查杀报告"].pressed.emit()
			ok = ok and game.desktop.screen == "report" and not game.session.active()
		elif action == "checkpoint":
			ok = slot.state == action and not entries["继续游戏"].disabled and entries["查看查杀报告"].disabled
			entries["继续游戏"].pressed.emit()
			await physics_frame
			ok = ok and game.session.card == &"ACCESS" and game.session.combat.max_hp == int(args[4])
			result.merge({"room":game.session.card, "capacity":game.session.combat.max_hp})
		else:
			ok = false
		result.merge({"state":slot.state, "screen":game.desktop.screen, "generation":slot.generation,
			"fingerprint":slot.fingerprint})
		ok = ok and game.flow.slot_info() == slot and game.music.starts == 0
		await load("res://tools/p5_wave2/audio_drain.gd").run(self, game)
		game.free()
	result["ok"] = ok
	FileAccess.open(out.path_join(action + ".json"), FileAccess.WRITE).store_line(JSON.stringify(result))
	quit(int(not ok))
