extends "res://tools/p3_f/chain_checks.gd"


# The host holds only this fixture's verified candidate directory without
# FILE_SHARE_DELETE, then releases the handle after the real commit returns.
class DirectoryLock extends Store:
	var rendezvous: String
	var attempt := 0
	var armed := false
	var timed_out := false

	func marker(name: String) -> String:
		return rendezvous.path_join("%d-%s" % [attempt, name])

	func wait_for(name: String) -> bool:
		var deadline := Time.get_ticks_msec() + 5000
		while not FileAccess.file_exists(marker(name)) and Time.get_ticks_msec() < deadline:
			OS.delay_msec(5)
		return FileAccess.file_exists(marker(name))

	func _at_boundary(phase: String, path: String) -> void:
		if phase != "prepared" or not armed:
			return
		attempt += 1
		var m := FileAccess.open(marker("request"), FileAccess.WRITE)
		m.store_string(path.get_base_dir().get_file())
		m.close()
		timed_out = not wait_for("locked")

	func release_lock() -> bool:
		FileAccess.open(marker("checked"), FileAccess.WRITE).close()
		return wait_for("released")


var observations := []
var recovery_events := []
var resource_events := []
var combat_events := []


func state() -> Dictionary:
	var slot := flow.slot_info()
	var snap: Dictionary = slot.snapshot
	return {"modal":flow.modal, "gen":session.generation, "at":session.logic_seconds,
		"hp":session.combat.hp,"max_hp":session.combat.max_hp,"energy":session.resources.energy,
		"card":session.card, "capacity":session.grid.function_state("Capacity"),
		"file_infected":session.grid.infected("REST.F"), "cp03":session.grid.function_state("CP-03"),
		"r6_open":session.grid.access_ready("R6"), "choice_valid":flow._valid_choice() if flow.modal == "checkpoint" else false,
		"disk":{"generation":slot.generation,"fingerprint":slot.fingerprint,"checkpoint":snap.get("checkpoint"),
		"hp":snap.get("hp"),"max_hp":snap.get("max_hp"),"energy":snap.get("energy")}}


func finish() -> void:
	trace.close()
	var f := FileAccess.open(out.path_join("results.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"physics_steps":steps,
		"observations":observations,"events":recovery_events,"resource_events":resource_events,
		"combat_events":combat_events},"  ",true,true))
	f.close()
	session.free()
	print("P3_FINAL_CP03 ",case_name," checks=",checks.size()," failures=",failures.size())
	quit(int(not failures.is_empty()))


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		quit(2)
		return
	out = args[0]
	var scratch: String = args[1]
	case_name = args[2]
	trace = FileAccess.open(out.path_join("trace.jsonl"), FileAccess.WRITE)
	root.add_child(session)
	session.lifecycle.connect(on_lifecycle)
	flow = Flow.new(session,scratch.path_join("slot"))
	if case_name.begins_with("restart-"):
		var saved := flow.slot_info()
		var cp03 := case_name == "restart-confirm"
		var expected_id := "CP-03" if cp03 else "CP-02"
		ck("fresh process reads committed generation",saved.ok and saved.snapshot.get("checkpoint") == expected_id and saved.generation == (3 if cp03 else 2))
		if not failures.is_empty() or not flow.retry():
			ck("fresh process reconstructed committed room",false)
			finish()
			return
		var loaded := state()
		ck("fresh process restores life, gate, F and account",session.card == (&"LINK-05" if cp03 else &"REST") and loaded.hp == (6 if cp03 else 3) and loaded.max_hp == (6 if cp03 else 5) and loaded.energy == 100 and loaded.r6_open == cp03 and loaded.capacity == ("spent" if cp03 else "locked"))
		observations.append({"after_restart":loaded})
		finish()
		return
	var spec := Space.new()
	spec.card = &"STORY"
	session.start(spec,7103)
	var media := DirectoryLock.new(scratch.path_join("slot"))
	media.rendezvous = scratch
	flow.store = media
	ck("legitimate story",flow.acknowledge_story())
	if not await store_cp("CP-01"):
		return
	await through_data()
	# Same low-life CP-02 condition as the original F chain.
	session.combat.set_life(1,5)
	if not await store_cp("CP-02"):
		return
	await take_crystal()
	await through_process()
	for i in 1802:
		await tick()
	await next("LINK-05")
	await tick(Vector2.ZERO,true)
	if not await open_cp("CP-03"):
		return
	var before := state()
	var world_before := session.grid.snapshot()
	ck("live CP-03 with earned crystal and old 3/5 CP-02",before.hp == 4 and before.max_hp == 6 and before.capacity == "spent" and not before.file_infected and before.energy < 100 and before.choice_valid and not before.r6_open and before.disk.checkpoint == "CP-02" and before.disk.hp == 3 and before.disk.max_hp == 5)
	if not failures.is_empty():
		finish()
		return
	observations.append({"before":before})
	flow.resolved.connect(func(k,g,t,d): recovery_events.append({"kind":k,"generation":g,"time":t,"detail":d.duplicate(true)}))
	session.resources.recorded.connect(func(e):
		var entry: Dictionary = e.duplicate(true)
		entry.erase("session_id")
		resource_events.append(entry))
	session.combat.resolved.connect(func(e): combat_events.append(e.duplicate(true)))
	var n := 2 if case_name == "confirm" else 1
	for i in n:
		media.armed = true
		var confirmed := flow.confirm()
		var released := media.release_lock()
		var after := state()
		var diag := media.last_write_failure.duplicate(true)
		observations.append({"failed_attempt":i+1,"diagnostic":diag,"after":after})
		ck("host locked candidate and actual publication failed",not media.timed_out and released and not confirmed and flow.last_error=="publish_candidate")
		ck("failure stage, Godot Error, source and target captured",diag.get("stage")=="publish_candidate" and diag.get("godot_error",0)!=OK and diag.get("source_exists",false) and not diag.get("target_exists",true) and diag.get("expected_generation")==3)
		ck("slot identity before/after and cleanup results captured",diag.has("cleanup") and diag.before == diag.after and diag.before.generation == 2 and diag.before.fingerprint==before.disk.fingerprint and diag.cleanup.record_error == OK and diag.cleanup.directory_error != OK and diag.cleanup.source_remains)
		ck("all live and disk fields including modal unchanged",after == before and session.grid.snapshot() == world_before)
		ck("failure emitted no repair, resource or recovery event",recovery_events.is_empty() and resource_events.is_empty() and combat_events.is_empty())
		if not failures.is_empty():
			finish()
			return
	media.armed = false
	match case_name:
		"confirm":
			ck("same modal succeeds on releasing obstruction",flow.confirm())
			var after := state()
			ck("HP/energy/activation/gate and new snapshot committed",after.hp == 6 and after.max_hp == 6 and after.energy == 100 and after.cp03 == "active" and after.r6_open and after.capacity=="spent" and after.disk.checkpoint == "CP-03" and after.disk.fingerprint != before.disk.fingerprint and after.disk.generation==3)
			ck("one matched resource reset and checkpoint receipt",resource_events.size()==1 and recovery_events.size()==1 and resource_events[0].kind=="checkpoint_reset" and resource_events[0].fingerprint==after.disk.fingerprint and recovery_events[0].kind=="checkpoint_committed" and recovery_events[0].detail.resource_sequence==resource_events[0].sequence)
			if not resource_events.is_empty():
				var row: Dictionary = resource_events[0]
				ck("reset delta, account, clock and checkpoint match",row.checkpoint == "CP-03" and row.generation == before.gen and row.time == before.at and row.before == before.energy and row.target == 100 and row.balance == row.target and row.actual == row.balance-row.before)
		"cancel":
			flow.cancel()
			ck("cancel retains qualification without opening R6",flow.can_checkpoint()=="CP-03" and state().disk == before.disk and not state().r6_open and state().hp == before.hp and state().energy == before.energy and recovery_events.is_empty() and resource_events.is_empty())
		"skip":
			ck("skip available after failed publication",flow.skip())
			ck("skip opens only live gate with old disk and balance",state().disk == before.disk and state().cp03 == "skipped" and state().r6_open and state().hp == before.hp and state().energy == before.energy and resource_events.is_empty() and recovery_events.size()==1 and recovery_events[0].kind=="checkpoint_skipped")
	observations.append({"final":state()})
	finish()
