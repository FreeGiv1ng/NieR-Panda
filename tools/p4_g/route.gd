extends "res://tools/p4_f_r01/route.gd"

const BOSS_KEY := "PANDA CORE"
var milestones := []
var recoveries := []
var decision := Vector2.ZERO
var observed_phases := []
var action_counts := {}
var seed_slot := {}
var terminal_events := {}

func window_sampler_script() -> Script:
	return load("res://tools/p4_g/window_sampler.gd")

func combat_event(event: Dictionary) -> void:
	super.combat_event(event)
	if s.card != &"B": return
	if event.type == "boss_phase":
		observed_phases.append(event.phase)
		milestones.append({"event":event.duplicate(true),"player":s.combat.hp,"balance":s.resources.energy,"tick":steps})
	if event.type == "boss_action":
		action_counts[event.module] = action_counts.get(event.module,0) + 1
	if event.type == "mission_terminal":
		milestones.append({"event":event.duplicate(true),"player":s.combat.hp,"tick":steps})

func record() -> void:
	super.record()
	if journal and s.card == &"B" and s.boss:
		note("boss_clock",{"phase":s.boss.phase,"next_fire":s.boss.next_fire,"charging":s.boss.scan_charging,
			"directions":s.boss.scan_direction,"paths":s.boss.scan_origins,"shielded":s.boss.shielded()})

func save_record() -> bool:
	seed_slot = flow.slot_info()
	var id: int = seed_slot.generation
	var path := slot.path_join("commit-%016d"%id).path_join("checkpoint.bin")
	return check("保存实际发布的战前二进制供独立进程继续",
		DirAccess.copy_absolute(path,folder.path_join("cp-%016d.bin"%id))==OK and FileAccess.get_sha256(path)==seed_slot.fingerprint,seed_slot)

func approach_core_access() -> bool:
	return await super.portal()


func portal() -> bool:
	if not await approach_core_access(): return false
	scenario = "CP-BOSS"
	if not await walk(Vector2.ZERO): return false
	var prior: Dictionary = flow.slot_info()
	key(KEY_E)
	if not check("战前点须主动确认，窗口保留旧档",ui.page=="checkpoint" and prior==flow.slot_info() and flow._decision=="CP-BOSS",where()): return false
	if not press_button("修复并记录"): return false
	await tick()
	if not check("正式战前快照满当前容量、满能并开门",flow.slot_info().snapshot.checkpoint=="CP-BOSS"
			and s.combat.hp==s.combat.max_hp and s.resources.energy==100 and s.grid.access_ready("B"),where()): return false
	return save_record()

func enter_arena() -> bool:
	scenario = "CORE ACCESS → B"
	if not await walk(Vector2(0,-4)): return false
	while s.logic_seconds < s.resources.pulse_ready:
		await tick()
	await tick(Vector2.UP,Vector3.ZERO,false,false,true)
	var balance: float = s.resources.energy
	for i in 450:
		if flow.phase=="boss_intro": break
		await tick(Vector2.UP)
	if not check("首战或重试均在实体门关闭后安全激活",s.card==&"B" and flow.phase=="boss_intro" and s.suspended
			and s.combat.shots.is_empty() and flow.closed_gates.B_ENTRY and balance<100,where()): return false
	var intro_step := steps
	var repeat_entry: bool = flow._boss_repeat
	for i in 260:
		if flow.phase=="battle": break
		await tick()
	var activation := {"repeat":repeat_entry,"elapsed_steps":steps-intro_step,"start_step":intro_step,"end_step":steps}
	note("activation",activation)
	if not check("控制交还时机符合首次及重试激活时长",steps-intro_step <= (60 if repeat_entry else 240)
			and (repeat_entry or steps-intro_step>=119),activation): return false
	return check("第一阶段从满 Boss 生命开始，沿路实付余额未被补满",flow.phase=="battle" and s.boss.phase==1
			and s.combat.targets[BOSS_KEY].hp==s.boss.max_hp and s.combat.shots.is_empty() and s.resources.energy<100,
			[where(),s.resources.energy])

# Search ordinary eight-direction movement inputs against current ballistic tracks.
# Prediction uses only already emitted rounds. Remain on the southern side of the arena.
func dodge(here: Vector2) -> Vector2:
	var nearest := []
	for shot in s.combat.shots.values():
		if shot.kind=="player": continue
		var p3: Vector3 = s.combat._position(shot,s.logic_seconds)
		var p := Vector2(p3.x,p3.z)
		if p.distance_to(here)<12:
			nearest.append([p,Vector2(shot.dir.x,shot.dir.z)*float(shot.speed)])
	var best := -INF
	var result := Vector2.ZERO
	for offset in [Vector2.ZERO,Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN,
			Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var dir: Vector2 = offset.normalized()
		var v := dir*7.5
		var end := here+v*0.65
		var score := -absf(end.y-9.6)*0.1-absf(end.x)*0.018
		score -= 8.0*(maxf(absf(end.x)-11,0)+maxf(6.8-end.y,0)+maxf(end.y-11.5,0))
		for pair: Array in nearest:
			var diff: Vector2 = pair[0]-here
			var vel: Vector2 = pair[1]-v
			var t := clampf(-diff.dot(vel)/maxf(vel.length_squared(),0.0001),0.04,0.65)
			var miss := (diff+vel*t).length()
			score -= 10.0*maxf(1.7-miss,0.0)*(1.05-t)
		if dir==decision: score+=0.18
		if score>best:
			best=score
			result=dir
	return result

func drive_combat(die_in: int) -> bool:
	var expose := false
	var trigger_hp := -1
	for i in 18000:
		if flow.victory_locked or ui.page=="failure": break
		var player: Vector3 = s.room.get_node("Cleaner").position
		var here := Vector2(player.x,player.z)
		if die_in>0 and s.boss.phase==die_in and not expose:
			expose=true
			trigger_hp=s.combat.hp
		if expose:
			await tick(Vector2(-6,3)-here)
			continue
		var id := BOSS_KEY
		for key_id in ["B.G1","B.G2","B.protector"]:
			if s.combat.targets.has(key_id) and s.combat.targets[key_id].hp>0:
				id=key_id
				break
		if i%4==0: decision=dodge(here)
		await tick(decision,s.combat.targets[id].point,not (id==BOSS_KEY and s.boss.shielded()))
	return (expose and trigger_hp>0 and ui.page=="failure") if die_in else flow.victory_locked

func encounter(die_in: int) -> bool:
	var actions_before: Dictionary = action_counts.duplicate()
	var previous: Array = observed_phases.duplicate()
	if not await enter_arena(): return false
	var reached_terminal := await drive_combat(die_in)
	var actual := {"where":where(),"phases":observed_phases.slice(previous.size()),"hp":s.combat.hp,"actions":action_counts.duplicate(),
			"steps":steps,"slot_state":flow.slot_info().state}
	if die_in:
		if not check("第 %d 阶段真实接触致死"%die_in,reached_terminal and s.combat.hp==0 and ui.page=="failure"
				and s.boss.phase==die_in and not flow.victory_locked and flow.slot_info()==seed_slot,actual): return false
		if not press_button("重新执行"): return false
		observe_room()
		recoveries.append({"phase":die_in,"tick":steps,"restored":where(),"fingerprint":flow.slot_info().fingerprint})
		return check("死亡后原 CP-BOSS 重建无遗留实体、感染及权益正确",s.card==&"ACCESS" and s.boss==null and s.combat.shots.is_empty()
				and s.combat.targets.is_empty() and s.deployment==null and s.combat.hp==seed_slot.snapshot.hp
				and s.resources.energy==seed_slot.snapshot.energy and s.grid.snapshot()==seed_slot.snapshot.world and flow.slot_info()==seed_slot,where())
	for module: String in ["B01","B02","B03","B04a","B04b","charge","lock","B05"]:
		if not check("本次成功战斗按阶段实际执行 "+module,action_counts.get(module,0)>actions_before.get(module,0),
				action_counts.get(module,0)-actions_before.get(module,0)): return false
	var completed: Dictionary = flow.slot_info()
	var victory_events: Dictionary = terminal_events.duplicate()
	await idle(10)
	actual.payload = completed.snapshot
	return check("连续三阶段真实击败、根净化及同槽发布",reached_terminal and actual.phases==[1,2,3]
			and victory_events=={"victory_locked":1,"final_root_released":1,"completion_recorded":1}
			and terminal_events==victory_events and flow.slot_info()==completed and flow.victory_locked and flow.completion_saved
			and flow.slot_info().state=="completed" and not s.grid.infected("B.ROOT") and s.combat.hp>0
			and s.combat.max_hp==seed_slot.snapshot.max_hp and s.combat.shots.is_empty(),actual)

func campaign_to_boundary() -> bool:
	return await super.play()


func play() -> bool:
	flow.resolved.connect(func(kind,_gen,_at,_detail):
		var event := str(kind)
		if event in ["victory_locked","final_root_released","completion_recorded"]:
			terminal_events[event]=terminal_events.get(event,0)+1)
	var args := OS.get_cmdline_user_args()
	var selected: String = args[3] if args.size()>3 else mode
	var full := selected in ["low","capacity"]
	if full:
		if not await campaign_to_boundary(): return false
	else:
		# These runs begin at the startup menu with a genuine binary CP-BOSS.
		# The inherited end-of-run tutorial assertions apply only to full routes.
		mode="readback"
		seed_slot=flow.slot_info()
		if not check("从有效 CP-BOSS 开始新进程",seed_slot.state=="checkpoint" and seed_slot.snapshot.checkpoint=="CP-BOSS",seed_slot): return false
		if not press_button("继续游戏"): return false
		observe_room()
		if not check("继续游戏实际重建完整原始战前状态",s.card==&"ACCESS" and s.grid.snapshot()==seed_slot.snapshot.world and s.combat.hp==seed_slot.snapshot.hp,where()): return false
	var passed := true
	if selected=="retries":
		for phase_index in [1,2,3]:
			if not await encounter(phase_index):
				passed=false
				break
	if passed: passed=await encounter(0)
	var report:=FileAccess.open(folder.path_join("boss.json"),FileAccess.WRITE)
	report.store_line(JSON.stringify(encode({"route":selected,"milestones":milestones,"recoveries":recoveries,
		"actions":action_counts,"phases":observed_phases,"state":where(),"passed":passed}),"  ",true,true))
	report.close()
	return passed
