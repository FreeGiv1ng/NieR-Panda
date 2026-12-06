extends "res://tools/p3_f/chain_checks.gd"

const Schema := preload("res://scripts/recovery/checkpoint_schema.gd")
var partial_r3: Array


func cleanse(x: float,z: float) -> void:
	if session.card == &"R3" and x == 0 and z == -5:
		# Clip peripheral cells of E without touching its anchor; keep the
		# source active for a scheduled spread before neutralizing it.
		await super.cleanse(-7,8)
		partial_r3 = session.grid.remaining("R3.E")
		ck("E partially infected after real pulse",session.grid.infected("R3.E") and partial_r3.size() in range(1,5))
		var first_spread := session.mission.next_spread
		while session.logic_seconds <= first_spread + DT:
			await tick()
		ck("real spread advanced",session.mission.next_spread > first_spread and session.grid.remaining("R3.E") == partial_r3)
	await super.cleanse(x,z)


func full_guard() -> void:
	await through_process()
	for i in 1802:
		await tick()
	ck("R5 real deadline",session.mission.gate_open() and session.mission.terminal_at == 30.0)
	await next("LINK-05")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	trace = FileAccess.open(out.path_join("trace.jsonl"),FileAccess.WRITE)
	root.add_child(session)
	session.lifecycle.connect(on_lifecycle)
	var spec := Space.new()
	spec.card = "STORY"
	session.start(spec,17012)
	var slot := str(args[1]).path_join("edge-slot")
	flow = Flow.new(session,slot)
	var commits: Array = []
	flow.resolved.connect(func(kind,gen,at,detail):
		commits.append(str(kind))
		record("recovery",{"event":kind,"generation":gen,"time":at,"detail":detail}))
	flow.acknowledge_story()
	case_name = "two skips"
	if not await store_cp("CP-01"):
		return
	var first := snapshot_event("first")
	await through_data()
	if not await open_cp("CP-02"):
		return
	if not prerequisite("CP02 skipped with no repair",flow.skip() and session.combat.hp == 4):
		return
	await full_guard()
	if not await open_cp("CP-03"):
		return
	if not prerequisite("CP03 skipped with no repair",flow.skip() and session.combat.hp == 4):
		return
	await next("R6")
	ck("two skips retain fingerprint",flow.slot_info().fingerprint == first.fingerprint)
	flow.pause()
	if not prerequisite("two skips retry CP01",flow.retry() and session.card == &"STORY" and session.combat.hp == 5):
		return
	case_name = "cleansed unclaimed F"
	await through_data()
	await cleanse(-2,0)
	var domains := session.grid.snapshot()
	ck("F unlocked, not claimed",session.grid.function_state("Capacity") == "ready" and session.combat.max_hp == 5)
	if not await store_cp("CP-02"):
		return
	var middle := snapshot_event("midpoint")
	var clock_left: float = middle.snapshot.missions.R3.spread_left
	ck("snapshot holds terminal spread offset",clock_left >= 0 and middle.snapshot.missions.R3.status == "success")
	await walk(3,0)
	ck("later F claimed",session.combat.max_hp == 6)
	flow.pause()
	if not prerequisite("F eligibility and life restored",flow.retry() and session.combat.max_hp == 5 and session.grid.function_state("Capacity") == "ready" and session.combat.hp == middle.hp):
		return
	ck("partial cells retained",session.grid.snapshot().zones == domains.zones and session.grid.remaining("R3.E") == partial_r3)
	ck("successful R3 cannot restart spread",not session.grid.source_active("R3"))
	await next("R3")
	ck("prior mission deadline and deployment restored",session.mission.status == "success" and session.mission.export_state(0).spread_left == clock_left)
	await next("REST")
	case_name = "low CP03"
	await full_guard()
	session.combat.set_life(1,5)
	session.resources.energy = 12
	if not await store_cp("CP-03"):
		return
	var first_energy := session.resources.energy
	ck("CP03 1/5 becomes 3/5",session.combat.hp == 3 and session.combat.max_hp == 5 and first_energy == 100)
	await tick(Vector2.ZERO,true)
	await tick()
	var spent := session.resources.energy
	ck("paid ability after CP03",spent < first_energy)
	await next("R6")
	ck("ordinary entry did not refill",is_equal_approx(spent,session.resources.energy))
	var old_generation := session.generation
	flow.pause()
	if not prerequisite("retry from 3 HP, CP energy restored exactly",flow.retry() and session.combat.hp == 3 and session.resources.energy == first_energy):
		return
	ck("old generation cannot commit outcome",not flow.accept_victory(old_generation,func(): return true) and not flow.victory_locked)
	case_name = "damaged restore"
	var slot_state := flow.slot_info()
	var record_path := slot.path_join(Store._name(slot_state.generation)).path_join(Store.RECORD)
	var f := FileAccess.open(record_path,FileAccess.WRITE)
	f.store_string("truncated")
	f.close()
	flow.pause()
	var previous := session.generation
	var actor := session.room
	var old_grid := session.grid.snapshot()
	ck("invalid disk cannot destroy active room",not flow.retry() and session.generation == previous and session.room == actor and session.grid.snapshot() == old_grid)
	ck("damaged slot preserved",FileAccess.get_file_as_string(record_path) == "truncated")
	flow.cancel()
	var begin := session.physics_step
	await tick(Vector2.RIGHT)
	ck("original room still controllable",session.physics_step == begin+1)
	ck("only completed decisions publish",commits.count("checkpoint_committed")==3 and commits.count("checkpoint_skipped")==2 and commits.count("checkpoint_restored")==3)
	trace.close()
	var file := FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"steps":steps,"display_frames":frames},"\t",true,true))
	file.close()
	session.free()
	print("P3F_EDGES checks=",checks.size()," failures=",failures.size()," steps=",steps)
	quit(int(not failures.is_empty()))
