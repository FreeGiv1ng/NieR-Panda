extends "res://tools/p3_final/cp03_probe.gd"

const RecoveryUI := preload("res://scripts/ui/recovery_ui.gd")


func checkpoint_state() -> Dictionary:
	var slot := flow.slot_info()
	return {"modal":flow.modal, "choice_valid":flow._valid_choice(), "suspended":session.suspended,
		"room":session.card, "generation":session.generation, "clock":session.logic_seconds,
		"hp":session.combat.hp, "max_hp":session.combat.max_hp, "energy":session.resources.energy,
		"cp01":session.grid.function_state("CP-01"), "p01":session.grid.access_ready("P-01"),
		"disk":{"state":slot.state, "generation":slot.generation, "fingerprint":slot.fingerprint,
			"checkpoint":slot.snapshot.get("checkpoint")}}


func contents(directory: String) -> Array:
	var entries := []
	if DirAccess.dir_exists_absolute(directory):
		for name in DirAccess.get_directories_at(directory):
			entries.append({"name":name, "files":Array(DirAccess.get_files_at(directory.path_join(name)))})
	return entries


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var scratch: String = args[1]
	case_name = args[2]
	trace = FileAccess.open(out.path_join("trace.jsonl"), FileAccess.WRITE)
	root.add_child(session)
	session.lifecycle.connect(on_lifecycle)
	var directory := scratch.path_join("slot")
	flow = Flow.new(session,directory)
	if case_name.begins_with("restart-"):
		var saved := flow.slot_info()
		ck("fresh process validates first generation", saved.ok and saved.generation == 1 and saved.snapshot.get("checkpoint") == "CP-01")
		if saved.ok and flow.retry():
			var restored := checkpoint_state()
			observations.append({"after_restart":restored, "directories":contents(directory)})
			ck("reloaded STORY checkpoint, life, energy, gate and spawn", session.card == &"STORY" and restored.hp == 5 and restored.max_hp == 5 and restored.energy == 100 and restored.cp01 == "active" and restored.p01 and session.room.get_node("Cleaner").position.is_equal_approx(saved.snapshot.spawn))
		else:
			ck("fresh process restored CP-01", false)
		finish()
		return
	var spec := Space.new()
	spec.card = &"STORY"
	session.start(spec,3858)
	ck("legitimate story", flow.acknowledge_story())
	var media := DirectoryLock.new(directory)
	media.rendezvous = scratch
	flow.store = media
	await walk(0,0)
	ck("empty slot at original dash step 28", steps == 28 and flow.can_checkpoint() == "CP-01" and flow.slot_info().state == "empty" and not DirAccess.dir_exists_absolute(directory))
	var ui := RecoveryUI.new()
	root.add_child(ui)
	ui.setup(flow)
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = true
	root.push_input(event,true)
	var before := checkpoint_state()
	var world := session.grid.snapshot()
	var buttons := ui._buttons.get_children().map(func(b): return b.text)
	ck("mandatory confirmation visible, suspended and eligible", ui.page == "checkpoint" and ui._shade.visible and before.modal == "checkpoint" and before.suspended and before.choice_valid and buttons == ["修复并记录","取消"])
	observations.append({"before":before,"buttons":buttons,"directories":contents(directory)})
	flow.resolved.connect(func(k,g,t,d): recovery_events.append({"kind":k,"generation":g,"time":t,"detail":d.duplicate(true)}))
	session.resources.recorded.connect(func(e):
		var row: Dictionary = e.duplicate(true)
		row.erase("session_id")
		resource_events.append(row))
	if failures.is_empty():
		media.armed = true
		var button: Button = ui._buttons.get_child(0)
		button.pressed.emit()
		var released := media.release_lock()
		var diag := media.last_write_failure
		var after := checkpoint_state()
		var dirs := contents(directory)
		observations.append({"after_failure":after,"diagnostic":diag,"directories":dirs,"feedback":ui._feedback.text})
		ck("actual rename denied at generation one", released and not media.timed_out and diag.get("stage") == "publish_candidate" and diag.get("godot_error",0) != OK and diag.get("expected_generation") == 1)
		ck("source present, target absent, disk identity stays empty", diag.get("source_exists") == true and diag.get("target_exists") == false and diag.before == diag.after and diag.before.state == "empty" and diag.before.generation == 0)
		ck("real cleanup removed file and locked empty directory remains", diag.cleanup.record_error == OK and diag.cleanup.directory_error != OK and diag.cleanup.source_remains and dirs.size() == 1 and dirs[0].name.begins_with("pending-") and dirs[0].files.is_empty())
		ck("live fields, disk and eligible confirmation unchanged", before == after and world == session.grid.snapshot() and ui.page == "checkpoint" and ui._shade.visible and ui._feedback.visible and ui._feedback.text.contains("publish_candidate") and not button.disabled)
		ck("failed action emitted no resource or recovery receipt", recovery_events.is_empty() and resource_events.is_empty())
		media.armed = false
		button.pressed.emit()
		var committed := checkpoint_state()
		observations.append({"final":committed,"directories":contents(directory)})
		ck("same button legally published CP-01 after release", ui.page.is_empty() and not ui._shade.visible and not committed.suspended and committed.disk.generation == 1 and committed.disk.checkpoint == "CP-01" and committed.cp01 == "active" and committed.p01)
		ck("single matching resource and commit receipt", recovery_events.size() == 1 and resource_events.size() == 1 and recovery_events[0].kind == "checkpoint_committed" and resource_events[0].kind == "checkpoint_reset" and recovery_events[0].detail.fingerprint == committed.disk.fingerprint and resource_events[0].fingerprint == committed.disk.fingerprint)
	ui.free()
	finish()
