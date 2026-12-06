extends "res://tools/p3_f/chain_checks.gd"

const UI := preload("res://scripts/ui/recovery_ui.gd")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	trace = FileAccess.open(out.path_join("trace.jsonl"),FileAccess.WRITE)
	root.add_child(session)
	session.lifecycle.connect(on_lifecycle)
	var spec := Space.new()
	spec.card = &"STORY"
	session.start(spec,3858)
	flow = Flow.new(session,str(args[1]).path_join("dash-slot"))
	flow.acknowledge_story()
	case_name = "CP03 high speed prompt"
	if not await store_cp("CP-01"):
		return
	await through_data()
	if not await store_cp("CP-02"):
		return
	await through_process()
	for i in 1802:
		await tick()
	await next("LINK-05")
	var ui := UI.new()
	root.add_child(ui)
	ui.setup(flow)
	var player := session.room.get_node("Cleaner")
	var from: Vector3 = player.position
	var original := flow.slot_info()
	await tick(Vector2.UP,false,true)
	var top_speed: float = player.motion_velocity.length()
	for i in 17:
		await tick()
		top_speed = maxf(top_speed,player.motion_velocity.length())
	ck("dash swept across the entire central band",from.z > 0.5 and player.position.z < -1.5 and top_speed > 19.99)
	ck("dash paid energy, did not record or skip",session.resources.energy < 100 and flow.slot_info().fingerprint == original.fingerprint and session.grid.function_state("CP-03") == "ready" and not session.grid.access_ready("R6"))
	ui._process(0.0)
	ck("far side retains visible interaction prompt",ui._hint.text.contains("CP-03") and flow.can_checkpoint() == "CP-03")
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = true
	root.push_input(event,true)
	var buttons := ui._buttons.get_children().map(func(b): return b.text)
	record("after_dash",{"from":from,"to":player.position,"top_speed":top_speed,"elapsed":session.logic_seconds,
		"speed":player.motion_velocity,"buttons":buttons,"page":ui.page,"modal":flow.modal})
	ck("fresh E opened real CP03 confirmation",ui.page == "checkpoint" and flow.modal == "checkpoint" and session.suspended)
	ck("optional point offers repair, immediate skip, cancel", buttons == ["修复并记录","跳过此点","取消"])
	if ui._buttons.get_child_count() >= 2:
		ui._buttons.get_child(1).pressed.emit()
	ck("explicit skip opened R6; CP02 retained",session.grid.access_ready("R6") and flow.slot_info().fingerprint == original.fingerprint and flow.slot_info().snapshot.checkpoint == "CP-02")
	trace.close()
	var f := FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"checks":checks,"failures":failures,"steps":steps,"display_frames":frames,
		"from":from,"to":player.position,"top_speed":top_speed,"response_buttons":buttons},"  ",true,true))
	f.close()
	ui.free()
	session.free()
	quit(int(not failures.is_empty()))
