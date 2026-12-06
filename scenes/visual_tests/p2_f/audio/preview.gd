extends Node

const TRACK = preload("track.gd")
var player := TRACK.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	var local_path := "user://p2f-approved-local.wav"
	var builtin = player.candidate(player.SAMPLE)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--f5-local="):
			local_path = arg.trim_prefix("--f5-local=")
		if arg == "--f5-no-builtin":
			builtin.path += ".missing"
	player.load_sources(builtin, player.candidate(local_path))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
		get_tree().paused = not get_tree().paused
		get_viewport().set_input_as_handled()
