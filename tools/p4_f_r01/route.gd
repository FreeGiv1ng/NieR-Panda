extends "res://tools/p4_f/route.gd"

const BRANCH_CENTER := Vector2(27,-22)


func pos() -> Vector2:
	var point := super.pos()
	if s.card == &"R5-S":
		point.x += BRANCH_CENTER.x
	return point


func window_sampler_script() -> Script:
	return preload("res://tools/p4_f_r01/window_sampler.gd")


func guard_sample(at: float) -> Dictionary:
	var sample := super.guard_sample(at)
	sample.merge({"wave":s.mission.wave_index,"total":s.mission.wave_total,"guard_started_at":s.mission.guard_started_at})
	return sample


func record() -> void:
	super.record()
	if journal and s.card in [&"R5", &"R5-S"]:
		note("wave_state", {"wave":s.mission.wave_index, "total":s.mission.wave_total,
			"file":s.grid.function_state("F"), "capacity":s.grid.function_state("Capacity"),
			"side_terminal":s.grid.room_terminal("R5-S"), "supply":s.mission.supply_active,
			"guard_started_at":s.mission.guard_started_at})


func approach_guard(use_bay: bool) -> bool:
	if not await fight_r4(): return false
	if use_bay:
		var hp: int = s.combat.hp
		if not await walk(Vector2(0,-6.5)) or not await pulse_at(Vector2(0,-11)): return false
		if not await walk(Vector2(-3,-11)) or not await walk(Vector2(0,-11)): return false
		if not check("H-03 实际领取",s.combat.hp==mini(s.combat.max_hp,hp+1),where()): return false
	if not await walk(Vector2(0,-14.5)): return false
	if not check("R5 准备区未启动守护",flow.phase=="prepare" and not s.mission.guard_running(),where()): return false
	if not await walk(Vector2(0,-12.8)) or not await walk(Vector2(-2,-14.6)): return false
	for i in 120:
		if flow.phase=="battle": break
		await tick(Vector2.UP)
	entered_at = s.mission.guard_started_at
	note("guard_start",guard_sample(entered_at))
	return check("R5 从第一波完整六段开战",s.card==&"R5" and flow.phase=="battle" and s.mission.integrity==6
		and s.mission.guard_running() and s.mission.wave_index==1 and s.mission.wave_total==3
		and not is_finite(s.mission.deadline),[where(),entered_at])


func fight_waves() -> bool:
	var guard: bool = s.card == &"R5"
	scenario = str(s.card) + " 波次清剿"
	var seen := {}
	var start: float = s.logic_seconds
	var issued := {}
	var peak := 0
	for i in 4800:
		if s.mission.status!="active": break
		var here: Vector3 = s.room.get_node("Cleaner").position
		var stand := Vector2(-2.3,4.8) if guard else Vector2(-3.5,3)
		var movement := stand-Vector2(here.x,here.z)
		var chosen := ""
		var best := INF
		seen[s.mission.wave_index] = true
		peak = maxi(peak,live_count())
		for id: String in s.deployment.actors:
			var target: Dictionary = s.combat.targets[id]
			if target.hp<=0: continue
			if not target.protector.is_empty() and s.combat.targets.has(target.protector) and s.combat.targets[target.protector].hp>0: continue
			var flying := 0
			for white: int in issued.get(id,[]):
				if s.combat.shots.has(white): flying += 1
			if flying>=target.hp: continue
			var weight := here.distance_to(target.point)
			var kind: String = s.deployment.actors[id].kind
			if kind=="N04" and weight < 5.5: weight -= 12
			if kind=="S-V02": weight -= 3
			if kind=="N01" and guard: weight -= 2
			if weight<best:
				best = weight
				chosen = id
		var aim: Vector3 = s.combat.targets[chosen].point if chosen!="" else Vector3.ZERO
		var before: int = s.combat._next_id
		await tick(movement,aim,chosen!="")
		if chosen!="":
			for id: int in s.combat.shots:
				if id>=before and s.combat.shots[id].kind=="player":
					issued.get_or_add(chosen,[]).append(id)
	var observed := {"card":s.card,"start":start,"end":s.mission.terminal_at,"duration":s.mission.terminal_at-start,
		"reason":s.mission.reason,"waves":seen.keys(),"initial":15 if guard else 11,"required":s.mission.required.keys(),
		"copy_count":s.deployment.room_count,"peak_live":peak,"life":[s.combat.hp,s.combat.max_hp],
		"integrity":s.mission.integrity}
	note("wave_result",observed)
	return check("全部波次与必要子代清剿后成功 "+str(s.card),seen.size()==(3 if guard else 2)
		and s.mission.status=="success" and s.combat.hp>0 and s.mission.integrity>0 and peak<=6 and live_count()==0
		and not s.mission.supply_active and s.deployment.pending.is_empty() and s.combat.shots.is_empty(),observed)


func branch(collect: bool) -> bool:
	scenario = "R5-S"
	if not await walk(Vector2(-2,-22)) or not await walk(Vector2(17.0,-22)): return false
	if not check("侧向进入独立准备区",s.card==&"R5-S" and flow.phase=="prepare" and s.deployment==null,where()): return false
	if not await walk(Vector2(15.8,-22)) or not await walk(Vector2(19.4,-22)): return false
	if not check("东侧两波启动，容量尚未领取",flow.phase=="battle" and s.mission.wave_total==2 and s.combat.max_hp==5,where()): return false
	if itinerary=="side_retry":
		for i in 2400:
			if ui.page=="failure": break
			await tick()
		if not check("支线真实战斗死亡",ui.page=="failure" and s.mission.reason=="player_dead"
				and flow.slot_info().snapshot.checkpoint=="CP-02",where()): return false
		if not press_button("重新执行"): return false
		observe_room()
		return check("支线失败回滚到 CP-02，上限和两房一起回滚",s.card==&"REST" and s.combat.max_hp==5
				and s.grid.room_terminal("R5-S")=="active" and s.grid.room_terminal("R5")=="active"
				and s.grid.function_state("Capacity")=="locked",where())
	if not await fight_waves(): return false
	if not await pulse_at(BRANCH_CENTER+Vector2(-2,0)): return false
	if not check("清场净化后可自主领取",s.grid.function_state("Capacity")=="ready" and s.combat.max_hp==5,where()): return false
	if collect:
		var hp: int = s.combat.hp
		if not await walk(BRANCH_CENTER+Vector2(3,0)): return false
		if not check("实际接近发放一次当前与容量各一",s.combat.hp==hp+1 and s.combat.max_hp==6 and s.grid.function_state("Capacity")=="spent",where()): return false
	if not await walk(Vector2(15.5,-22)) or not await walk(Vector2(18,-22)): return false
	if not check("支线清场后原路回访保持状态",s.card==&"R5-S" and s.mission.status=="success" and s.deployment==null
		and s.grid.function_state("Capacity")==("spent" if collect else "ready"),where()): return false
	if collect:
		var life := [s.combat.hp,s.combat.max_hp]
		if not await walk(BRANCH_CENTER+Vector2(3,0)): return false
		if not check("重复靠近无二次扩容",life==[s.combat.hp,s.combat.max_hp],where()): return false
	if not await walk(Vector2(15.5,-22)) or not await walk(Vector2(0,-22)): return false
	return check("原路返回已完成守护",s.card==&"R5" and s.mission.status=="success" and not s.mission.guard_running(),where())


func lose_node() -> bool:
	scenario = "第一波节点毁坏"
	for i in 1800:
		if s.mission.status!="active": break
		var target := ""
		for id: String in s.combat.targets:
			if id != "R5.W1.1" and s.combat.targets[id].hp>0:
				target = id
				break
		var here: Vector3 = s.room.get_node("Cleaner").position
		var aim: Vector3 = s.combat.targets[target].point if target!="" else Vector3.ZERO
		await tick(Vector2(-4-here.x,6-here.z),aim,target!="")
	return check("保留节点攻击者至节点实际毁坏",flow.failure_reason()=="node_destroyed" and s.mission.integrity==0
		and s.combat.hp>0 and ui.page=="failure",[where(),s.mission.terminal_at])


func cp03_approach(skip_it: bool) -> bool:
	scenario = "LINK-05"
	var terminal: float = s.mission.terminal_at
	var integrity: int = s.mission.integrity
	if not await walk(Vector2(-2,-28.5)) or not await walk(Vector2(0,-31.8)): return false
	for i in 36: await tick(Vector2.UP,Vector3.ZERO,false,i==0)
	if not check("未决闸阻止 R6，路过与闪避无自动选择",s.card==&"LINK-05" and ui.page==""
			and not s.grid.access_ready("R6") and flow.can_checkpoint()=="CP-03",where()): return false
	if not await walk(Vector2(0,-29.5)): return false
	if not check("回返守护保持实际绝对终态",s.card==&"R5" and s.mission.status=="success"
			and s.mission.terminal_at==terminal and s.mission.integrity==integrity and not s.mission.supply_active and live_count()==0,where()): return false
	if not await walk(Vector2(0,-32)) or not await choice("CP-03",skip_it): return false
	if not skip_it:
		var saved: Dictionary = flow.slot_info().snapshot.missions.R5
		if not check("CP-03 保留三波守护真实终态",saved.reason=="guard_waves_completed"
			and is_equal_approx(saved.terminal_at,terminal) and saved.integrity==integrity,[entered_at,terminal,saved]): return false
	return await enter_r6()


func selected_itinerary() -> String:
	var args := OS.get_cmdline_user_args()
	return args[3] if args.size()>3 else mode


func play() -> bool:
	itinerary = selected_itinerary()
	flow.r6_expanded = itinerary!="original"
	var low := itinerary=="low"
	var both_skipped := itinerary=="skip_both"
	var skip03 := itinerary in ["skip_both","skip_third"]
	var visit := itinerary in ["capacity","skip_third","unclaimed","side_retry"]
	route_name = "shield" if low or both_skipped else "suppress"
	tactic = "kill"
	if not await teaching() or not await checkpoint() or not await transfer(): return false
	if not await r1(false) or not await r2("zero") or not await prepare_r3() or not await approach_rest(true): return false
	if not await walk(Vector2(0,-69)) or not await choice("CP-02",low or both_skipped) or not await p02(): return false
	if not await approach_guard(not low): return false
	if itinerary=="node_retry":
		tactic = "node_failure"
		if not await lose_node() or not press_button("重新执行"): return false
		observe_room()
		if not await reload_and_verify() or not await approach_guard(true): return false
		tactic = "kill"
	if not await fight_waves(): return false
	if visit and not await branch(itinerary!="unclaimed"): return false
	if itinerary=="side_retry": return true
	if not await cp03_approach(skip03): return false
	if skip03:
		if not await death_retry("CP-01" if both_skipped else "CP-02"): return false
		return check("未保存的支线与容量回滚",s.grid.room_terminal("R5-S")=="active" and s.combat.max_hp==5
			and s.grid.function_state("Capacity")!="spent",where())
	if low:
		if not check("未领 F 的七敌 R6 入场正好 3/5",s.combat.hp==3 and s.combat.max_hp==5 and live_count()==7,where()): return false
		if not await death_retry("CP-03"): return false
	var copies := 2 if itinerary=="capacity" else 1 if itinerary=="node_retry" else 0
	if not await R6Driver.fight(self,copies,itinerary=="capacity"): return false
	return await portal()
