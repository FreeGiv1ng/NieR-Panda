extends SceneTree

const VIEW := preload("res://tools/p2_f/audio_review.tscn")


func _initialize() -> void:
	run.call_deferred()


func press(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = pressed
		root.push_input(event)


func run() -> void:
	var view = VIEW.instantiate()
	root.add_child(view)
	await process_frame
	var player = view.player
	var routes: Array[Dictionary] = []
	var success := true
	for key in [0, KEY_2, KEY_3, KEY_1]:
		if key:
			press(key)
		await process_frame
		var wanted: String = {0: "builtin", KEY_2: "external", KEY_3: "silent", KEY_1: "builtin"}[key]
		var valid: bool = player.selected == wanted and player.playing == (wanted != "silent")
		success = success and valid
		routes.append({"source": player.selected, "playing": player.playing,
				"loader_decisions": player.decisions.duplicate(true), "ok": valid})
	var starts: int = player.starts
	press(KEY_ESCAPE)
	var during: bool = paused and player.playing
	press(KEY_ESCAPE)
	var resume_ok: bool = during and not paused and player.playing and player.starts == starts
	# Only the repeatable probe runner creates this copy, with its own sample hash.
	var control = load("res://negative_control.gd").new()
	root.add_child(control)
	var path := "res://negative_control.bin"
	var candidate: Dictionary = control.candidate(path)
	var authenticated: bool = candidate.id == control.ID and candidate.allowed and FileAccess.get_sha256(path) == candidate.sha256 and candidate.sha256 == control.DIGEST
	control.load_sources(candidate, control.candidate(path + ".missing"))
	var decode_fallback: bool = authenticated and control.decisions.size() == 2 and control.decisions[0].result == "decode" and control.decisions[1].result == "missing" and control.selected == "silent" and not control.playing and control.stream == null
	print("F5_REVIEW ", JSON.stringify({
		"engine": Engine.get_version_info().string, "driver": AudioServer.get_driver_name(),
		"manual_judgment": "pending", "menu_routes": routes, "esc_pause_resume_smoke": resume_ok,
		"decode_control": {"id": candidate.id, "sha256": candidate.sha256, "authenticated": authenticated,
			"decisions": control.decisions, "selected": control.selected, "starts": control.starts,
			"playing": control.playing, "cleared_stream": control.stream == null, "ok": decode_fallback},
	}))
	player.stop()
	player.stream = null
	view.free()
	control.free()
	await create_timer(0.25).timeout
	quit(0 if success and resume_ok and decode_fallback else 1)
