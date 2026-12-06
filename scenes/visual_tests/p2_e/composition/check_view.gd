extends SceneTree

const Scene := preload("res://scenes/visual_tests/p2_e/composition/inspection.tscn")
var checks := {}
var failed: Array[String] = []
var viewer

func _initialize() -> void:
	run.call_deferred()

func check(label: String, ok: bool) -> void:
	checks[label] = ok
	if not ok:
		failed.append(label)
		push_error(label)

func keypress(code: int) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	viewer._input(event)

func run() -> void:
	viewer = Scene.instantiate()
	root.add_child(viewer)
	await process_frame
	for i in viewer.Cards.KEYS.size():
		if i < 9:
			keypress(KEY_1+i)
		else:
			keypress(KEY_TAB)
		var key: String = viewer.Cards.KEYS[i]
		check(key+" selection", viewer.key == key)
		check(key+" initial", viewer.clip_time == 0 and not viewer.playing and viewer.probes.probe_index == 0)
		check(key+" cues", viewer.cue_times.size() > 1 and viewer.cue_times.size() == viewer.cue_titles.size())
		var first_room: Node = viewer.room
		keypress(KEY_RIGHT)
		check(key+" seek", viewer.cue == 1 and not viewer.playing)
		keypress(KEY_SPACE)
		check(key+" playback", viewer.playing)
		keypress(KEY_SPACE)
		check(key+" pause", not viewer.playing)
		keypress(KEY_R)
		check(key+" replay", viewer.clip_time == 0 and viewer.playing)
		keypress(KEY_D)
		check(key+" reference", viewer.probes.probe_index == 1 and not viewer.playing)
		keypress(KEY_D)
		check(key+" artificial", viewer.probes.probe_index == 2)
		var target: Node3D = viewer.probes.target_node
		var before := target.visible
		keypress(KEY_V)
		check(key+" remove sample", not target.visible and not viewer.show_target)
		keypress(KEY_V)
		check(key+" restore sample", target.visible == before and viewer.show_target)
		keypress(KEY_F3)
		keypress(KEY_F4)
		check(key+" cull only optional layers", viewer.room.camera.get_cull_mask_value(1) and not viewer.room.camera.get_cull_mask_value(19) and not viewer.room.camera.get_cull_mask_value(20))
		keypress(KEY_F2)
		check(key+" envelope overlay",viewer.get_node("Stage/Envelopes").visible)
		keypress(KEY_ESCAPE)
		check(key+" teardown",not is_instance_valid(first_room) and viewer.room != null)
		check(key+" reset", viewer.clip_time == 0 and viewer.cue == 0 and not viewer.playing and viewer.probes.probe_index == 0 and viewer.low_detail and viewer.pollution and viewer.show_target and not viewer.get_node("Stage/Envelopes").visible)
		var direct: Node = viewer.room
		for cy in 3:
			viewer.sample_at(viewer.duration * 0.77)
			viewer.sample_at(0)
		check(key+" fixed scene root during seeks",viewer.room == direct)
	keypress(KEY_F1)
	check("hide instructions",not viewer.get_node("Controls").visible)
	keypress(KEY_F1)
	check("show instructions",viewer.get_node("Controls").visible)
	viewer.free()
	await process_frame
	var out := OS.get_cmdline_user_args()
	if out.size() == 1:
		var file := FileAccess.open(out[0],FileAccess.WRITE)
		file.store_line(JSON.stringify({"checks":checks,"failures":failed},"  "))
		file.close()
	print("E5 viewer ", checks.size()," checks, failures ",failed)
	quit(int(not failed.is_empty()))

