extends "res://tools/p4_b/route.gd"

const BlockedCandidate := preload("res://tools/p3_f/chain_checks.gd").Obstruction
const Space := preload("res://scripts/recovery/recovery_space.gd")
const CampaignArea := preload("res://scripts/levels/p4_b_space.gd")
const Session := preload("res://scripts/core/game_session.gd")
const Grid := preload("res://scripts/world/infection_world.gd")
var observations := []


func _checkpoint_state() -> Dictionary:
	var saved: Dictionary = flow.slot_info()
	return {"page":ui.page, "phase":flow.phase, "time":s.logic_seconds,
		"hp":s.combat.hp, "energy":s.resources.energy, "world":s.grid.snapshot(),
		"suspended":s.suspended, "gate":s.grid.access_ready("P-01"), "slot":saved,
		"generation":s.generation}


func _incomplete() -> bool:
	check("profile starts in T1", s.card == &"T1" and not flow.tutorial_completed()
		and flow.slot_info().state == "empty" and ui.page == "", where())
	if not await wait_battle("T1") or not await resolve_enemies(): return false
	if not await wait_battle("T2"): return false
	# Crossing back through the southern gate, even by dash, cannot retire
	# or restart this live encounter.
	await tick(Vector2.DOWN, Vector3.BACK, false, true)
	for i in 42: await tick(Vector2.DOWN)
	check("T2 closed southern gate blocks an actual dash", s.card==&"T2" and flow.phase=="battle"
		and absf(pos().y-(-10.5-0.43)) < 0.01 and flow.closed_gates.get("T2_ENTRY")==true, where())
	return check("quit an unfinished teaching run in T2", not flow.tutorial_completed()
		and s.mission.status == "active" and flow.slot_info().state == "empty", where())


func _finish_teaching() -> bool:
	check("restart after unfinished T2 opens T1", s.card == &"T1" and not flow.tutorial_completed()
		and ui.page == "" and s.grid.room_terminal("T1") == "active", where())
	if not await wait_battle("T1"): return false
	for i in 210:
		if s.combat.hp<5: break
		await tick()
	var wounded: int = s.combat.hp
	if not await resolve_enemies() or not await wait_battle("T2"): return false
	check("wounded teaching advance retains actual HP", wounded==4 and s.combat.hp==wounded, where())
	if not await resolve_enemies(): return false
	await idle(2)
	return check("marker written at genuine T2 success before leaving the room",
		s.card == &"T2" and s.mission.status == "success" and flow.tutorial_completed()
		and flow.slot_info().state == "empty", where())


func _skip_and_checkpoint() -> bool:
	if not check("marker-only profile offers teaching choice", ui.page=="startup"
		and flow.tutorial_completed() and flow.slot_info().state=="empty", where()): return false
	if not press_button("跳过已完成教学"): return false
	observe_room()
	check("skip still requires anomaly and checkpoint", s.card == &"STORY" and flow.phase=="story"
		and not s.grid.story_complete() and not s.grid.access_ready("P-01"), where())
	key(KEY_E)
	await tick()
	if not await walk(Vector2(0,-32)): return false
	# Spend energy through the real pulse channel, so a spurious repair or
	# account reset during failed publication is independently observable.
	await tick(Vector2.ZERO, Vector3.FORWARD, false, false, true)
	await tick()
	key(KEY_E)
	var media := BlockedCandidate.new(slot)
	flow.store = media
	var before := _checkpoint_state()
	observations.append({"before":before})
	var resets := []
	var commits := []
	s.resources.recorded.connect(func(row):
		if row.kind=="checkpoint_reset": resets.append(row.fingerprint))
	flow.resolved.connect(func(kind, _gen, _at, detail):
		if kind==&"checkpoint_committed": commits.append(detail.fingerprint))
	media.armed = true
	if not press_button("修复并记录"): return false
	var after := _checkpoint_state()
	observations.append({"blocked":after, "diagnostic":media.last_write_failure})
	check("controlled failure leaves window, world, energy, empty disk and gate unchanged",
		before == after and before.page=="checkpoint" and before.energy<100
		and media.last_write_failure.get("stage")=="open_candidate" and flow._valid_choice()
		and not after.gate and resets.is_empty() and commits.is_empty())
	media.armed = false
	if not press_button("修复并记录"): return false
	observations.append({"committed":_checkpoint_state(),"resets":resets,"commits":commits})
	return check("same window committed once and opened P-01", ui.page==""
		and s.grid.access_ready("P-01") and resets.size()==1 and resets==commits
		and flow.slot_info().generation==1 and flow.slot_info().fingerprint==commits[0], where())


# Geometric probes clone a world that arrived at the bay by live play. Only
# their starting HP and position are fixture inputs; eligibility, purification
# and passage come from the successful upstream encounter on this run.
func station(index: int) -> bool:
	var id := "H-0%d" % index
	if not check(id+" actual readiness before geometric probes", s.grid.function_state(id)=="ready",
			s.grid.function_state(id)): return false
	for initial in [[1.101,4], [1.1,4], [1.1,5]]:
		var probe := Session.new()
		probe.room_factory = CampaignArea.create
		root.add_child(probe)
		var world := Grid.new()
		world.restore(s.grid.snapshot())
		var spec := Space.new()
		spec.card = s.card
		var origin := Vector3(-3.0+float(initial[0]),0,0)
		var hp := int(initial[1])
		var started := probe.replace_room(spec, s.initial_seed, world, hp, 5, 100, origin)
		if started:
			probe.set_physics_process(false)
			probe._physics_process(DT)
			probe._physics_process(DT)
		var should_claim: bool = initial[0] <= 1.1 and hp<5
		check(id+" radius "+str(initial[0])+" initial HP "+str(hp), started
			and probe.combat.hp == hp+int(should_claim)
			and (world.function_state(id)=="spent")==should_claim,
			{"origin":origin,"hp":probe.combat.hp,"state":world.function_state(id)})
		probe.free()
	return await super.station(index)


func _reopen() -> bool:
	if not await continue_game() or not await transfer(): return false
	if not await r1(false) or not await wait_battle("R2"): return false
	if not await walk(Vector2(-8,-16)) or not await walk(Vector2(-8,-29.3)): return false
	if not await pulse_at(Vector2(-3,-29.5)): return false
	check("H-02 precleans during live R2, reward still gated",
		s.mission.status=="active" and s.grid.function_state("H-02")=="conditional",where())
	if not await resolve_enemies(): return false
	await idle(2)
	if not check("R2 opened H-02 and stopped danger", s.grid.function_state("H-02")=="ready"
		and s.grid.floor_at("R2", Vector3(-4,0,0))==0,where()): return false
	if not await walk(Vector2(0,-29.5)) or not await walk(Vector2(0,-33)): return false
	return await station(2)


func _scan_gates() -> Dictionary:
	var rows := {}
	for id in ["T1","T2_ENTRY","T2","STORY_ENTRY"]:
		var shape: CollisionShape3D = s.room.get_node("GateBarrier/"+id)
		rows[id] = {"closed":flow.closed_gates.get(id,false),"blocks":not shape.disabled,
			"visible":s.room.get_node("Gates/"+id).visible}
	return rows


func _gate_roundtrip(restoring: bool, skipping: bool) -> bool:
	if restoring:
		if not await continue_game(): return false
	elif skipping:
		if not press_button("新游戏") or not press_button("跳过已完成教学"): return false
		observe_room()
		if not await checkpoint(): return false
	else:
		if not await teaching() or not await checkpoint(): return false
	var gates := _scan_gates()
	var reference: String = slot.get_base_dir().path_join("skip.json" if skipping else "played.json")
	if not restoring:
		var file := FileAccess.open(reference,FileAccess.WRITE)
		file.store_string(JSON.stringify(gates))
		file.close()
	else:
		var original = JSON.parse_string(FileAccess.get_file_as_string(reference))
		check("saved and restored logical, movement and visual gates match",gates==original,
			{"saved":original,"restored":gates})
	observations.append({"snapshot":flow.slot_info().fingerprint,"gates":gates,
		"terminals":s.grid.snapshot().terminals})
	# Walk south through the real doorway. On the played route continue
	# through the completed T2 to its far door, which still blocks T1.
	for i in 230: await tick(Vector2.DOWN)
	if skipping:
		check("skipped teaching remains unreachable beyond STORY entrance",s.card==&"STORY"
			and absf(pos().y+27.931)<0.01,where())
	else:
		check("can return from STORY to finished T2 but its southern door still blocks T1",
			s.card==&"T2" and absf(pos().y+10.931)<0.01 and s.deployment==null
			and s.mission.status=="success",where())
	return true


func _retry_gate() -> bool:
	if not await wait_battle("T1") or not await resolve_enemies() or not await wait_battle("T2"): return false
	var original := _scan_gates()
	if not await kill_by_exposure(): return false
	var fresh := _scan_gates()
	check("T2 retry preserves closed southern gate on first restored state",
		fresh.T2_ENTRY == original.T2_ENTRY, {"before":original,"after":fresh})
	await tick(Vector2.DOWN, Vector3.BACK, false, true)
	for i in 55: await tick(Vector2.DOWN)
	return check("immediate retreat after retry cannot enter T1", s.card==&"T2"
		and absf(pos().y+10.931)<0.01 and _scan_gates().T2_ENTRY.blocks,where())


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=3:
		quit(2)
		return
	folder = args[0]
	slot = args[1]
	mode = args[2]
	await physics_frame
	campaign = load("res://scenes/game/campaign.tscn").instantiate()
	campaign.slot_directory = slot
	root.add_child(campaign)
	s = campaign.session
	flow = campaign.flow
	ui = campaign.ui
	observe_room()
	scenario = mode
	var ok := false
	match mode:
		"unfinished": ok = await _incomplete()
		"restart": ok = await _finish_teaching()
		"skip-cp": ok = await _skip_and_checkpoint()
		"restore-bays": ok = await _reopen()
		"gate-record": ok = await _gate_roundtrip(false, false)
		"gate-restore": ok = await _gate_roundtrip(true, false)
		"gate-skip-record": ok = await _gate_roundtrip(false, true)
		"gate-skip-restore": ok = await _gate_roundtrip(true, true)
		"gate-t2-retry": ok = await _retry_gate()
	check("process completed",ok,where())
	var file := FileAccess.open(folder.path_join("results.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(encode({"checks":checks,"failures":failures,"steps":steps,
		"phases":phase_log,"observations":observations}),"  ",true,true))
	file.close()
	print("P4B_PROFILE ",mode," ",checks.size()," checks ",failures)
	campaign.free()
	quit(int(not failures.is_empty()))
