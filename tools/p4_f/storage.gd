extends "res://tools/p4_e/route.gd"

const LockStore := preload("res://tools/p3_final/cp03_probe.gd").DirectoryLock
var observations := []
var resets := []
var committed := []
var rendezvous: String

func state() -> Dictionary:
	var d: Dictionary = flow.slot_info()
	return {"hp":s.combat.hp,"cap":s.combat.max_hp,"energy":s.resources.energy,
		"clock":s.logic_seconds,"generation":s.generation,"world":s.grid.snapshot(),
		"capacity":s.grid.function_state("Capacity"),"file_infected":s.grid.infected("REST.F"),
		"page":ui.page,"modal":flow.modal,"valid_choice":flow.modal=="checkpoint" and flow._valid_choice(),
		"gates":flow.closed_gates.duplicate(),"p02":s.grid.access_ready("P-02"),"r6":s.grid.access_ready("R6"),
		"disk":{"generation":d.generation,"fingerprint":d.fingerprint,"cp":d.snapshot.get("checkpoint",""),
		"hp":d.snapshot.get("hp",0),"cap":d.snapshot.get("max_hp",0)}}

func checkpoint_button(id: String, skip_it := false) -> bool:
	if not await walk(Vector2(0,-69 if id=="CP-02" else -32)): return false
	if mode=="locks" and id=="CP-02" and not await pulse_at(Vector2(0,-69)): return false
	key(KEY_E)
	if not check(id+" preview",ui.page=="checkpoint" and flow._decision==id,ui._body.text): return false
	observations.append({"preview":ui._body.text})
	if not press_button("取消"): return false
	check(id+" still available after cancel",flow.can_checkpoint()==id and ui.page=="",where())
	key(KEY_E)
	var before := state()
	if skip_it:
		if not press_button("跳过此点"): return false
		return check(id+" skip retains original slot, life and energy",state().disk==before.disk and s.combat.hp==before.hp and s.resources.energy==before.energy and s.grid.function_state(id)=="skipped",state())
	if mode=="locks":
		var media := LockStore.new(slot)
		media.rendezvous=rendezvous
		media.attempt=1 if id=="CP-03" else 0
		flow.store=media
		media.armed=true
		var received := [resets.size(),committed.size()]
		if not check("publication starts at a real depleted balance",before.energy<100.0,before.energy): return false
		if not press_button("修复并记录"): return false
		var released := media.release_lock()
		var after := state()
		var diag: Dictionary = media.last_write_failure.duplicate(true)
		observations.append({"denied":id,"before":before,"after":after,"diagnostic":diag})
		if not check(id+" verified candidate rename fails with existing slot intact",
			released and not media.timed_out and diag.get("stage")=="publish_candidate" and diag.godot_error!=OK and diag.before==diag.after and diag.before.fingerprint==before.disk.fingerprint and diag.expected_generation==before.disk.generation+1 and before==after and received==[resets.size(),committed.size()],diag): return false
		media.armed=false
	var indices := [resets.size(),committed.size()]
	if not press_button("修复并记录"): return false
	var saved := state()
	observations.append({"committed":id,"after":saved,"before":before,"receipt":committed.back() if committed.size()>0 else {}})
	return check(id+" commits repair and account exactly once",saved.disk.cp==id and saved.disk.generation==before.disk.generation+1 and saved.hp==mini(saved.cap,before.hp+2) and saved.energy==100 and flow.can_checkpoint()=="" and resets.size()==indices[0]+1 and committed.size()==indices[1]+1 and resets.back().fingerprint==saved.disk.fingerprint and committed.back().resource_sequence==resets.back().sequence,saved)

func observe_room() -> void:
	var previous := observed_generation
	super.observe_room()
	if observed_generation!=previous:
		s.resources.recorded.connect(func(e):
			if e.kind=="checkpoint_reset": resets.append(e.duplicate(true)))

func file_ready() -> bool:
	if not await pulse_at(Vector2(-2,-67)): return false
	return check("real pulse unlocks file, independent node still unclaimed",
		not s.grid.infected("REST.F") and s.grid.function_state("Capacity")=="ready" and s.combat.max_hp==5,where())

func claim() -> bool:
	var hp: int=s.combat.hp
	if not await walk(Vector2(3,-67)): return false
	if not check("swept contact awards +1 current and maximum",s.combat.hp==hp+1 and s.combat.max_hp==6 and s.grid.function_state("Capacity")=="spent",where()): return false
	if not await pulse_at(Vector2(3,-67)) or not await walk(Vector2(0,-66)) or not await walk(Vector2(3,-67)): return false
	return check("repeat pulse and re-entry keep the node spent",s.combat.hp==hp+1 and s.combat.max_hp==6,where())

func p02() -> bool:
	var file_node: WeakRef = weakref(s.infection_view.functions.F)
	var capacity_node: WeakRef = weakref(s.infection_view.functions.Capacity)
	var account = s.resources
	if not await super.p02(): return false
	return check("P-02 releases REST file and capacity views and closes old resources",
		file_node.get_ref()==null and capacity_node.get_ref()==null and not account.active,where())

func r4_to_guard() -> bool:
	if not await fight_r4(): return false
	var hp: int=s.combat.hp
	if not await walk(Vector2(0,-6.5)) or not await pulse_at(Vector2(0,-11)): return false
	if not await walk(Vector2(-3,-11)) or not await walk(Vector2(0,-11)): return false
	if not check("H03 observes actual cap",s.combat.hp==mini(s.combat.max_hp,hp+1),where()): return false
	if not await walk(Vector2(0,-14.3)) or not await walk(Vector2(0,-12.8)) or not await walk(Vector2(0,-14.6)): return false
	if mode=="five": await idle(72)
	if not await walk(Vector2(-2,-14.6)): return false
	for i in 100:
		if flow.phase=="battle": break
		await tick(Vector2.UP)
	entered_at=s.mission.guard_started_at
	return check("clock starts on actual entry",s.mission.deadline==entered_at+30.0 and s.mission.guard_running(),where())

func rollback(skip_it: bool) -> bool:
	if not await file_ready() or not await claim() or not await p02(): return false
	for i in 3600:
		if ui.page=="failure": break
		await tick()
	if not check("real R4 death",s.combat.hp==0 and ui.page=="failure",where()): return false
	if not press_button("重新执行"): return false
	observe_room()
	if not check("death rewinds unsaved F and capacity",s.grid.infected("REST.F") and s.grid.function_state("Capacity")=="locked" and s.combat.max_hp==5 and s.combat.hp==(5 if skip_it else 3) and s.card==(&"STORY" if skip_it else &"REST"),state()): return false
	if skip_it: return true
	if not await return_trip() or not await file_ready() or not await claim(): return false
	key(KEY_ESCAPE)
	if not press_button("新游戏") or not press_button("跳过已完成教学"): return false
	observe_room()
	return check("new run resets capacity",s.combat.hp==5 and s.combat.max_hp==5 and s.grid.infected("REST.F") and s.grid.function_state("Capacity")=="locked" and flow.slot_info().state=="empty",state())

func test_route() -> bool:
	route_name="budget" if mode=="five" else "suppress"
	tactic="kill"
	if not await teaching() or not await checkpoint() or not await transfer(): return false
	if not await r1(false) or not await r2("zero") or not await prepare_r3() or not await approach_rest(mode!="full"): return false
	if mode=="full":
		if not check("natural full-health REST arrival",s.combat.hp==5 and s.combat.max_hp==5,where()): return false
	if mode in ["locks","full","five"]:
		if not await file_ready(): return false
		if mode!="five" and not await claim(): return false
	if not await checkpoint_button("CP-02",mode=="skipback"): return false
	if mode in ["rollback","skipback"]: return await rollback(mode=="skipback")
	if mode=="full" and not check("full six saved at CP-02",state().disk.hp==6 and state().disk.cap==6,state()): return false
	if not await p02() or not await r4_to_guard() or not await guard_fight(): return false
	if not await walk(Vector2(-2,-28.5)) or not await walk(Vector2(0,-29.25)): return false
	if not await walk(Vector2(0,-32)) or not await walk(Vector2(0,-29.9)) or not await walk(Vector2(0,-32)): return false
	if not await pulse_at(Vector2(0,-32)): return false
	if mode=="full" and not check("full six before CP-03",s.combat.hp==6 and s.combat.max_hp==6,state()): return false
	if not await checkpoint_button("CP-03"): return false
	var raw: Dictionary=flow._missions.R5
	var d: Dictionary=flow.slot_info().snapshot
	observations.append({"runtime_R5":raw,"saved_R5":d.missions.R5})
	var short_guard := d.duplicate(true)
	short_guard.missions.R5.terminal_at = 29.9
	var long_guard := d.duplicate(true)
	long_guard.missions.R5.terminal_at = 30.1
	return check("v1 persists elapsed time and rejects under/over duration",raw.guard_started_at==entered_at and raw.terminal_at==entered_at+30.0 and not d.missions.R5.has("guard_started_at") and is_equal_approx(d.missions.R5.terminal_at,30.0) and flow.Schema.validate(d) and not flow.Schema.validate(short_guard) and not flow.Schema.validate(long_guard),[raw,d.missions.R5])

func readback() -> bool:
	var args := OS.get_cmdline_user_args()
	var cp: String=args[3]
	var expected: String=args[4]
	var cap: int=int(args[5])
	if not press_button("继续游戏"): return false
	observe_room()
	var data := state()
	observations.append({"restored":data,"timing_us":flow.restore_metrics})
	if not check("fresh process restores exact generation fingerprint and cap",data.disk.cp==cp and data.disk.fingerprint==expected and data.disk.cap==cap and s.combat.hp==data.disk.hp and s.combat.max_hp==cap and s.resources.energy==100 and not s.suspended,data): return false
	if cp!="CP-03": return true
	if not await walk(Vector2(0,-29.7)): return false
	if not check("cleared R5 restores terminal",s.card==&"R5" and s.mission.status=="success" and not s.mission.guard_running() and not s.mission.supply_active and s.deployment==null and s.combat.shots.is_empty(),where()): return false
	var integrity: int=s.mission.integrity
	var supply_receipts := []
	s.resources.recorded.connect(func(e):
		if e.kind=="supply": supply_receipts.append(e.duplicate(true)))
	if not await pulse_at(Vector2(-3,-18)): return false
	await idle(90)
	if not check("completed R5 stays dormant inside supply zone",s.mission.integrity==integrity and s.deployment==null and not s.mission.supply_active and supply_receipts.is_empty() and s.combat.shots.is_empty(),where()): return false
	if not await walk(Vector2(0,-32)) or not await wait_battle("R6"): return false
	var expected_count := 3 if args.has("--r6-three") else 7
	if args.has("--legacy-slot"):
		observations.append({"saved_mission":flow.slot_info().snapshot.missions.R5,
			"r6_required":s.mission.required.keys(),"r6_at":s.logic_seconds,"where":where()})
	return check("new-process campaign enters R6 with sealed roster",s.mission.required.size()==expected_count and s.mission.roster_sealed and not s.suspended and flow.closed_gates.R6_ENTRY,where())

func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder=args[0]
	slot=args[1]
	mode=args[2]
	rendezvous=slot.get_base_dir()
	journal=FileAccess.open(folder.path_join("trace.jsonl"),FileAccess.WRITE)
	await physics_frame
	campaign=load("res://scenes/game/campaign.tscn").instantiate()
	campaign.slot_directory=slot
	root.add_child(campaign)
	s=campaign.session
	flow=campaign.flow
	ui=campaign.ui
	s.lifecycle.connect(func(k,_owner,_gen,_seq,_step,_at):
		if k==&"session_ready": observe_room())
	flow.resolved.connect(func(k,_g,_at,d):
		if k==&"checkpoint_committed": committed.append(d.duplicate(true)))
	observe_room()
	var ok := await readback() if mode=="read" else await test_route()
	check("selected route completed",ok,where())
	var file := FileAccess.open(folder.path_join("results.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(encode({"mode":mode,"checks":checks,"failures":failures,"steps":steps,
		"observations":observations,"final":state(),"phases":phase_log}),"  ",true,true))
	file.close()
	journal.close()
	campaign.free()
	print("P4F storage ",mode," steps=",steps," failures=",failures)
	quit(int(not failures.is_empty()))
