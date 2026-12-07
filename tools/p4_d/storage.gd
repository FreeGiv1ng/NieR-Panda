extends "res://tools/p4_c/route.gd"

## F5 gameplay reaches REST normally. Only arrival HP is a fixture variable
## for contrasting full-health and low-health transactions at identical inputs.
const Obstruct := preload("res://tools/p3_f/chain_checks.gd").Obstruction
var observations := []
var resets := []
var commits := []


func slot_identity() -> Dictionary:
	var data: Dictionary = flow.slot_info()
	return {"generation":data.generation,"fingerprint":data.fingerprint,
		"room":data.snapshot.get("room",""),"cp":data.snapshot.get("checkpoint",""),
		"saved_hp":data.snapshot.get("hp",0),"state":data.state}


func state() -> Dictionary:
	return {"slot":slot_identity(),"world":s.grid.snapshot(),"hp":s.combat.hp,"energy":s.resources.energy,
		"page":ui.page,"suspended":s.suspended,"clock":s.logic_seconds,"phase":flow.phase,
		"gates":flow.closed_gates.duplicate(),"transfer":s.grid.access_ready("P-02"),
		"session_generation":s.generation}


func to_rest() -> bool:
	if not await teaching() or not await checkpoint() or not await transfer():
		return false
	if not await r1(false) or not await r2("zero") or not await prepare_r3():
		return false
	if not await resolve_enemies() or not await pulse_at(Vector2(0,-50)) or not await pulse_at(Vector2(6,-43)):
		return false
	if not await walk(Vector2(0,-54.5)) or not await walk(Vector2(0,-65)):
		return false
	return check("F5 reaches REST from three successful rooms",s.card==&"REST" and flow.phase=="passage"
		and ["R1","R2","R3"].all(func(k): return s.grid.room_terminal(k)=="success") and s.deployment==null,where())


func roundtrip(label_: String) -> bool:
	var gates: Dictionary = flow.closed_gates.duplicate()
	if not await walk(Vector2(0,-60)): return false
	check(label_+" return to completed R3, original entry remains closed",s.card==&"R3" and flow.phase=="clear"
		and s.deployment==null and s.mission.status=="success" and flow.closed_gates.get("R3_ENTRY",false),where())
	if not await walk(Vector2(0,-69)): return false
	return check(label_+" walk back into REST",s.card==&"REST" and flow.phase=="passage" and gates==flow.closed_gates,where())


func checkpoint_transaction() -> bool:
	if not await to_rest() or not await roundtrip("before decision"):
		return false
	var original := slot_identity()
	if not await walk(Vector2(0,-71)): return false
	key(KEY_E)
	await tick()
	check("no automatic save or skip and P-02 refuses departure", not s.grid.access_ready("P-02") and ui.page==""
		and s.card==&"REST" and flow.phase=="passage" and slot_identity()==original,state())
	# Exercise a real dash through the checkpoint with no explicit choice.
	await tick(Vector2.DOWN,Vector3.BACK,false,true)
	await idle(24)
	check("passing by dash is not a decision",slot_identity()==original and not s.grid.access_ready("P-02"),where())
	if not await walk(Vector2(0,-69)): return false
	var initial_hp := 5 if mode=="full" else 1
	s.combat.set_life(initial_hp,5)
	await tick(Vector2.ZERO,Vector3.FORWARD,false,false,true)
	await tick()
	key(KEY_E)
	var displayed: String = ui._body.text
	observations.append({"window":displayed,"before":state(),"fixture_hp":initial_hp})
	check("real choice displays current health, postrepair, old CP-01, overwrite and skip destination",
		ui.page=="checkpoint" and s.suspended and displayed.contains("当前生命 %d / 5" % initial_hp)
		and displayed.contains("修复后 %d / 5"%mini(5,initial_hp+2)) and displayed.contains("覆盖")
		and displayed.contains("CP-01") and displayed.contains("STORY") and displayed.contains("跳过"),displayed)
	if not press_button("取消"): return false
	check("cancel resumes and keeps choice eligible",ui.page=="" and flow.can_checkpoint()=="CP-02" and slot_identity()==original,where())
	key(KEY_E)
	s.resources.recorded.connect(func(e):
		if e.kind=="checkpoint_reset": resets.append(e.fingerprint))
	flow.resolved.connect(func(kind,_gen,_at,detail):
		if kind==&"checkpoint_committed": commits.append(detail.fingerprint))
	var before := state()
	if mode!="full":
		var media := Obstruct.new(slot)
		flow.store = media
		media.armed = true
		if not press_button("修复并记录"): return false
		var after := state()
		observations.append({"after_failure":after,"io":media.last_write_failure})
		check("real candidate-open failure leaves original disk, resources, eligibility and P-02 unchanged",
			after==before and before.energy<100 and original.cp=="CP-01" and original.generation==1
			and media.last_write_failure.get("stage")=="open_candidate" and not media.last_write_failure.cleanup.source_remains
			and flow._valid_choice() and resets.is_empty() and commits.is_empty(), media.last_write_failure)
		media.armed = false
	if mode=="skip":
		if not press_button("取消"): return false
		key(KEY_E)
		if not press_button("跳过此点"): return false
		check("explicit skip after cancellation leaves low HP, energy and CP-01 fingerprint unchanged",s.combat.hp==initial_hp
			and s.resources.energy==before.energy and slot_identity()==original and s.grid.function_state("CP-02")=="skipped"
			and resets.is_empty() and commits.is_empty(),state())
	else:
		if not press_button("修复并记录"): return false
		var saved := slot_identity()
		check("one committed CP-02 installs generation 2 with same-window repair and reset",
			saved.cp=="CP-02" and saved.room=="REST" and saved.generation==2 and saved.fingerprint!=original.fingerprint
			and commits==[saved.fingerprint] and resets==commits and saved.saved_hp==mini(5,initial_hp+2)
			and s.combat.hp==saved.saved_hp and s.resources.energy==100 and s.grid.function_state("CP-02")=="active",state())
	observations.append({"decided":state(),"commits":commits,"resets":resets})
	var decided := slot_identity()
	key(KEY_E)
	check("decision grants passage exactly once",ui.page=="" and flow.can_checkpoint()=="" and s.grid.access_ready("P-02")
		and slot_identity()==decided,where())
	return await roundtrip("after decision")


func restore() -> bool:
	var before := slot_identity()
	if not press_button("继续游戏"): return false
	observe_room()
	observations.append({"readback":state(),"restore_metrics":flow.restore_metrics})
	if mode=="read-skip":
		return check("new process after skip restores old CP-01",before.cp=="CP-01" and before.generation==1
			and s.card==&"STORY" and s.combat.hp==5 and s.grid.room_terminal("R3")=="active"
			and not s.grid.access_ready("P-02") and slot_identity()==before,where())
	if not check("new process reads exact saved 3 HP CP-02 without F",before.cp=="CP-02" and before.generation==2
			and s.card==&"REST" and s.combat.hp==3 and s.combat.max_hp==5 and s.resources.energy==100
			and s.grid.function_state("Capacity")!="spent" and s.grid.access_ready("P-02")
			and not s.suspended and slot_identity()==before,where()): return false
	if not await roundtrip("new process") or not await walk(Vector2(0,-71)): return false
	key(KEY_E)
	for _i in 100:
		await tick()
		if s.card==&"R4" and flow.phase=="battle": break
	return check("same P-02 accepts reloaded player and preserves disk",s.card==&"R4" and flow.phase=="battle"
		and s.mission.required.size()==3 and s.combat.hp==3 and slot_identity()==before,where())


func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder=args[0]
	slot=args[1]
	mode=args[2]
	await physics_frame
	campaign=load("res://scenes/game/campaign.tscn").instantiate()
	campaign.slot_directory=slot
	root.add_child(campaign)
	s=campaign.session
	flow=campaign.flow
	ui=campaign.ui
	observe_room()
	var ok := await restore() if mode.begins_with("read-") else await checkpoint_transaction()
	check("selected transaction path finished",ok,where())
	var f := FileAccess.open(folder.path_join("results.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify(encode({"mode":mode,"observations":observations,"checks":checks,"failures":failures,
		"steps":steps,"phases":phase_log,"final_slot":slot_identity()}),"  ",true,true))
	f.close()
	print("P4D storage ",mode," ",checks.size()," failures=",failures)
	campaign.free()
	quit(int(not failures.is_empty()))
