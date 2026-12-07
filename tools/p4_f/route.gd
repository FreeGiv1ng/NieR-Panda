extends "res://tools/p4_e/route.gd"

const R6Driver := preload("res://tools/p4_f/r6_route.gd")
var itinerary := ""


func window_sampler_script() -> Script:
	return preload("res://tools/p4_f/window_sampler.gd")


func record() -> void:
	super.record()
	if journal and s.card in [&"REST",&"R5",&"LINK-05",&"R6",&"ACCESS"]:
		note("progression", {"capacity":s.grid.function_state("Capacity"), "file_infected":s.grid.infected("REST.F"),
			"cp02":s.grid.function_state("CP-02"), "cp03":s.grid.function_state("CP-03"),
			"p03":s.grid.access_ready("P-03"), "owned":flow._owned_fingerprint, "suspended":s.suspended})


func choice(id: String, skip_it: bool) -> bool:
	scenario = id
	var old: Dictionary = flow.slot_info()
	var hp: int = s.combat.hp
	var energy: float = s.resources.energy
	key(KEY_E)
	if not check("主动窗口含旧档与预计生命 "+id, ui.page=="checkpoint" and id in ui._title.text
			and old.snapshot.checkpoint in ui._body.text and str(mini(s.combat.max_hp,hp+2)) in ui._body.text,ui._body.text): return false
	key(KEY_ESCAPE)
	if not check("取消后原档可重开 "+id,ui.page=="" and flow.can_checkpoint()==id and old==flow.slot_info(),where()): return false
	key(KEY_E)
	if not press_button("跳过此点" if skip_it else "修复并记录"): return false
	var saved: Dictionary = flow.slot_info()
	note("decision", {"id":id,"old":old,"new":saved,"before":[hp,energy],"after":[s.combat.hp,s.resources.energy]})
	if skip_it:
		return check("明确跳过保留档与当局资源 "+id,saved==old and s.combat.hp==hp and s.resources.energy==energy
				and s.grid.function_state(id)=="skipped" and flow.can_checkpoint()=="",where())
	return check("正式提交后一次修复、满能、关窗 "+id,saved.snapshot.checkpoint==id
			and saved.generation==old.generation+1 and saved.snapshot.hp==mini(hp+2,s.combat.max_hp)
			and s.combat.hp==saved.snapshot.hp and saved.snapshot.max_hp==s.combat.max_hp and s.resources.energy==100
			and s.grid.function_state(id)=="active" and flow.can_checkpoint()=="",[where(),saved])


func r5_entry_without_bay() -> bool:
	if not await fight_r4(): return false
	if not await walk(Vector2(0,-14.5)) or not await walk(Vector2(-2,-14.6)): return false
	for i in 100:
		if flow.phase=="battle": break
		await tick(Vector2.UP)
	entered_at = s.mission.deadline-30.0
	note("guard_start",guard_sample(entered_at))
	return check("未取 H03 以 1 HP 进入守护",s.card==&"R5" and flow.phase=="battle" and s.combat.hp==1,where())


func cp03_approach(skip_it: bool) -> bool:
	scenario = "LINK-05"
	var live_terminal: float = s.mission.terminal_at
	var integrity: int = s.mission.integrity
	if not await walk(Vector2(-2,-28.5)) or not await walk(Vector2(0,-31.8)): return false
	# Cross the whole confirmation interval while holding movement. It must remain undecided.
	for i in 36: await tick(Vector2.UP,Vector3.ZERO,false,i==0)
	if not check("未决闸阻止 R6，路过与闪避无自动选择",s.card==&"LINK-05" and ui.page==""
			and not s.grid.access_ready("R6") and flow.can_checkpoint()=="CP-03",where()): return false
	if not await walk(Vector2(0,-29.5)): return false
	if not check("守护成功后回返保留终态，停止部署供能",s.card==&"R5" and s.mission.status=="success"
			and s.mission.integrity==integrity and is_equal_approx(s.mission.terminal_at,live_terminal)
			and not s.mission.supply_active and live_count()==0,where()): return false
	if not await walk(Vector2(0,-32)) or not await choice("CP-03",skip_it): return false
	if not skip_it:
		var saved: Dictionary = flow.slot_info().snapshot
		if not check("实际绝对截止与版本一已持久化时长",is_equal_approx(live_terminal-entered_at,30)
				and is_equal_approx(saved.missions.R5.terminal_at,30) and saved.missions.R5.integrity==integrity,
				[entered_at,live_terminal,saved.missions.R5]): return false
	return await enter_r6()


func enter_r6() -> bool:
	if not await walk(Vector2(0,-35.4)): return false
	if not check("R6 准备区可返回",s.card==&"R6" and flow.phase=="prepare" and s.deployment==null,where()): return false
	if not await walk(Vector2(0,-32)) or not await walk(Vector2(0,-35.5)): return false
	for i in 80:
		if flow.phase=="battle": break
		await tick(Vector2.UP)
	return check("R6 首次越线后封返",s.card==&"R6" and flow.phase=="battle" and flow.closed_gates.R6_ENTRY
			and not s.grid.access_ready("P-03") and live_count()==(7 if flow.r6_expanded else 3),where())


func death_retry(id: String) -> bool:
	scenario = "R6 failure"
	var saved: Dictionary = flow.slot_info()
	for i in 2400:
		if ui.page=="failure": break
		await tick()
	if not check("R6 真实弹体或追击接触致死",ui.page=="failure" and s.mission.reason=="player_dead"
			and s.combat.hp==0 and saved.snapshot.checkpoint==id,where()): return false
	if not press_button("重新执行"): return false
	observe_room()
	if not check("重建最近有效档 "+id,str(s.card)==saved.snapshot.room and s.combat.hp==saved.snapshot.hp
			and s.combat.max_hp==saved.snapshot.max_hp and s.grid.snapshot()==saved.snapshot.world
			and flow.slot_info()==saved,[where(),saved.fingerprint]): return false
	if id=="CP-03":
		if not await walk(Vector2(0,-29.5)): return false
		await idle(90)
		if not check("CP03 重建的守护任务无新敌、节点伤害或供能",s.card==&"R5" and s.mission.status=="success"
				and not s.mission.supply_active and live_count()==0 and s.combat.shots.is_empty()
				and s.mission.integrity==saved.snapshot.missions.R5.integrity and not s.mission.guard_running(),where()): return false
		if not await walk(Vector2(0,-32)): return false
		return await enter_r6()
	return true


func portal() -> bool:
	scenario = "P-03"
	if not await walk(Vector2(0,-53)): return false
	# Create outstanding paid cooldowns immediately before the single transfer input.
	await tick(Vector2.ZERO,Vector3.FORWARD,true,false,true)
	var hp := [s.combat.hp,s.combat.max_hp]
	var balance: float = s.resources.energy
	var delays := [maxf(0,s.resources.pulse_ready-s.logic_seconds),maxf(0,s.resources.fast_after-s.logic_seconds),
			maxf(0,s._next_shot-s.logic_seconds)]
	var world: Dictionary = s.grid.snapshot()
	var room: WeakRef = weakref(s.room)
	var combat: WeakRef = weakref(s.combat)
	var deployment: WeakRef = weakref(s.deployment)
	var account = s.resources
	key(KEY_E)
	if not check("传输抽离锁定输入",flow.phase=="extract" and s.suspended,where()): return false
	for i in 100:
		if flow.phase=="reconstruct": break
		await tick()
	var restored := [s.resources.pulse_ready,s.resources.fast_after,s._next_shot]
	if not check("CORE ACCESS 单向重组继承生命能量、冷却与世界",s.card==&"ACCESS" and s.room.sector=="CORE"
			and flow.phase=="reconstruct" and s.suspended and hp==[s.combat.hp,s.combat.max_hp] and balance==s.resources.energy
			and world==s.grid.snapshot() and pos().distance_to(Vector2(0,3))<0.001
			and is_equal_approx(restored[0],delays[0]) and is_equal_approx(restored[1],delays[1]) and is_equal_approx(restored[2],delays[2]),
			[where(),hp,balance,s.resources.energy,delays,restored]): return false
	if not check("旧房间、战斗、部署器已释放且旧账户已关闭",room.get_ref()==null and combat.get_ref()==null
			and deployment.get_ref()==null and not account.active,where()): return false
	for i in 90:
		if flow.phase=="boundary": break
		await tick()
	key(KEY_E)
	if not await walk(Vector2(2,2)): return false
	return check("安全入口恢复控制，无反向传输、Boss 检查点或胜利",s.card==&"ACCESS" and flow.phase=="boundary"
			and not s.suspended and s.deployment==null and flow.can_checkpoint()=="" and ui.page=="" and not flow.victory_locked,where())


func play() -> bool:
	var args := OS.get_cmdline_user_args()
	itinerary = args[3] if args.size()>3 else mode
	flow.r6_expanded = itinerary!="original"
	var low := itinerary=="low"
	var both_skipped := itinerary=="skip_both"
	var skip03 := itinerary in ["skip_both","skip_third"]
	var capacity := itinerary=="capacity"
	tactic = "kill"
	route_name = "shield" if low or both_skipped else "suppress"
	if not await teaching() or not await checkpoint() or not await transfer(): return false
	if not await r1(false) or not await r2("zero") or not await prepare_r3() or not await approach_rest(true): return false
	if capacity:
		if not await pulse_at(Vector2(-2,-67)) or not await walk(Vector2(3,-67)): return false
		if not check("净化 F 后近距领取容量",s.combat.max_hp==6 and s.combat.hp==2 and s.grid.function_state("Capacity")=="spent",where()): return false
	if not await walk(Vector2(0,-69)) or not await choice("CP-02",low or both_skipped) or not await p02(): return false
	if low:
		if not await r5_entry_without_bay(): return false
	elif not await r4_to_guard(): return false
	if itinerary=="node_retry":
		tactic = "node_failure"
		if not await guard_fight() or not press_button("重新执行"): return false
		observe_room()
		if not await reload_and_verify() or not await r4_to_guard(): return false
		tactic = "kill"
	if not await guard_fight() or not await cp03_approach(skip03): return false
	if skip03: return await death_retry("CP-01" if both_skipped else "CP-02")
	if low and not await death_retry("CP-03"): return false
	var copies := 2 if itinerary=="capacity" else 1 if itinerary=="node_retry" else 0
	if not await R6Driver.fight(self,copies,capacity): return false
	return await portal()
