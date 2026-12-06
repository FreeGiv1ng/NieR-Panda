extends SceneTree

const PREVIEW = preload("res://scenes/visual_tests/p2_f/audio/preview.tscn")
var rows := []
var failures := []
var samples := []
var wraps := 0
var previous := -1.0
var largest_gap := 0.0
var preview
var player


func _initialize() -> void:
	run.call_deferred()


func check(label: String, ok: bool, evidence: Variant) -> void:
	rows.append({"label":label,"pass":ok,"evidence":evidence})
	if not ok:
		failures.append(label)


func esc() -> void:
	for press in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = press
		root.push_input(key)


func observe(count: int) -> void:
	for i in range(count):
		await create_timer(0.042, true).timeout
		var pos: float = player.get_playback_position()
		if previous >= 0:
			var step: float = fposmod(pos - previous, 1.0)
			largest_gap = maxf(largest_gap, step)
			if pos + 0.5 < previous:
				wraps += 1
		samples.append({"usec":Time.get_ticks_usec(),"paused":paused,"position":pos,"playing":player.playing})
		previous = pos


func run() -> void:
	preview = PREVIEW.instantiate()
	root.add_child(preview)
	player = preview.player
	await process_frame
	var local := "user://f5-local-copy.wav"
	var bad := "user://f5-invalid.wav"
	var file := FileAccess.open(local,FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes(player.SAMPLE))
	file.close()
	file = FileAccess.open(bad,FileAccess.WRITE)
	file.store_string("invalid WAV bytes")
	file.close()
	var builtin: Dictionary = player.candidate(player.SAMPLE)
	var external: Dictionary = player.candidate(local)
	var missing: Dictionary = player.candidate(local + ".missing")
	var invalid: Dictionary = player.candidate(bad)
	var wrong_id := builtin.duplicate()
	wrong_id.id = "different-track"
	var forbidden := external.duplicate()
	forbidden.allowed = false
	var player_id: int = player.get_instance_id()
	check("builtin valid and playing",player.selected == "builtin" and player.playing and player.stream.mix_rate == 48000,player.decisions.duplicate(true))
	await observe(12)
	esc()
	var before_wraps := wraps
	var pause_elapsed := Time.get_ticks_usec()
	await observe(26)
	check("Esc pause continues audio",paused and wraps > before_wraps and player.playing,{"paused_wall_us":Time.get_ticks_usec()-pause_elapsed})
	var before: float = player.get_playback_position()
	esc()
	var after: float = player.get_playback_position()
	check("resume retains position",not paused and fposmod(after-before,1.0)<0.10,[before,after])
	for i in range(18):
		esc()
		await observe(1)
	check("rapid pause resume, singleton",not paused and player_id == player.get_instance_id() and player.starts == 1 and root.find_children("*","AudioStreamPlayer",true,false).size()==1,{"toggles":18,"starts":player.starts})
	check("forward loop boundaries",wraps >= 2 and largest_gap < 0.3 and player.stream.loop_end==48000,{"wraps":wraps,"max_sampled_step_sec":largest_gap,"loop_frames":player.stream.loop_end})
	for pair in [["missing -> local",missing,external,"external","missing"],["invalid -> local",invalid,external,"external","digest"],["identity -> local",wrong_id,external,"external","identity"],["invalid external -> silent",missing,invalid,"silent","missing"],["both missing -> silent",missing,missing,"silent","missing"],["identity + unlicensed -> silent",wrong_id,forbidden,"silent","identity"]]:
		player.load_sources(pair[1],pair[2])
		await process_frame
		var ok: bool = player.selected==pair[3] and player.playing==(pair[3]!="silent") and player.decisions[0].result==pair[4]
		if pair[0] == "identity + unlicensed -> silent":
			ok = ok and player.decisions[1].result == "permission"
		check(pair[0],ok,player.decisions.duplicate(true))
	var start := Engine.get_process_frames()
	for i in range(8):
		await process_frame
	var room = preview.get_node("Room")
	check("silent viewer keeps processing",Engine.get_process_frames()>=start+7 and room.map_pointer(room.content_rect.get_center()).xz!=null and not player.playing,{"frames":Engine.get_process_frames()-start})
	var result := {"driver":AudioServer.get_driver_name(),"output_device":AudioServer.output_device,"mix_rate":AudioServer.get_mix_rate(),"checks":rows,"failures":failures,"position_samples":samples}
	print("F5_AUDIO ",JSON.stringify(result))
	preview.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
