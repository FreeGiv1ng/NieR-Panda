extends "res://tools/p4_d_balance/route.gd"

var guard_route := ""
var tactic := ""
var entered_at := 0.0

func window_sampler_script() -> Script:
	return preload("res://tools/p4_e/window_sampler.gd")

func guard_sample(at: float) -> Dictionary:
	return {"at":at,"start":entered_at,"deadline":s.mission.deadline,"hp":s.combat.hp,
		"energy":s.resources.energy,"integrity":s.mission.integrity,"generation":s.generation,
		"expanded":flow.guard_expanded,"tactic":tactic,"node_first":flow.guard_node_first,
		"blocking":flow.guard_blocking,"status":s.mission.status,"reason":s.mission.reason}

func combat_event(event: Dictionary) -> void:
	super.combat_event(event)
	if s.card == &"R5" and event.type == "mission_terminal":
		note("guard_end",guard_sample(event.time))

func r4_to_guard() -> bool:
	if not await fight_r4(): return false
	var entrance_hp: int = s.combat.hp
	if not await walk(Vector2(0,-6.5)) or not await pulse_at(Vector2(0,-11)): return false
	if not await walk(Vector2(-3,-11)) or not await walk(Vector2(0,-11)): return false
	if not check("R4 成功后 H-03 结算真实缺血",s.combat.hp==mini(5,entrance_hp+1),where()): return false
	if not await walk(Vector2(0,-14.3)): return false
	if not check("步入 R5 准备区保留回返",s.card==&"R5" and flow.phase=="prepare" and not is_finite(s.mission.deadline),where()): return false
	if not await walk(Vector2(0,-12.8)) or not await walk(Vector2(0,-14.6)): return false
	if not await walk(Vector2(-2,-14.6)): return false
	for i in 100:
		if flow.phase=="battle": break
		await tick(Vector2.UP)
	if not check("跨越激活边界启动新的完整守护",s.card==&"R5" and flow.phase=="battle"
			and s.mission.integrity==6 and absf(s.mission.deadline-s.logic_seconds-30)<0.00001,where()): return false
	entered_at = s.mission.deadline-30.0
	note("guard_start",guard_sample(entered_at))
	return true

func attack_target() -> String:
	var ids: Array = s.deployment.actors.keys()
	var here: Vector3 = s.room.get_node("Cleaner").position
	var best := INF
	var chosen := ""
	for id: String in ids:
		var target: Dictionary = s.combat.targets[id]
		if target.hp<=0: continue
		var chase: bool = s.deployment.actors[id].kind=="N04"
		match tactic:
			"node_failure": continue
			"player_failure":
				if chase: continue
			"intercept":
				if not chase: continue
			"mixed":
				if id in ["R5.A1","R5.C3"]: continue
		var weight: float = here.distance_to(target.point)
		if chase and weight<4.0: weight -= 20.0
		if weight<best:
			best = weight
			chosen = id
	return chosen

func intercept_target() -> Dictionary:
	var here: Vector3 = s.room.get_node("Cleaner").position
	var node_point := Vector3(0,0,4)
	var best := INF
	var chosen := {}
	for shot: Dictionary in s.combat.shots.values():
		if shot.kind != "y": continue
		var offset: Vector3 = node_point-shot.pos
		offset.y = 0
		var along := offset.dot(shot.dir)
		if along<=0 or (offset-shot.dir*along).length()>1.0: continue
		if along<best:
			best = along
			chosen = shot
	if chosen.is_empty(): return {}
	var aim: Vector3 = chosen.pos
	for iteration in 4:
		aim = chosen.pos + chosen.dir*chosen.speed*here.distance_to(aim)/16.0
	return {"aim":aim,"distance":here.distance_to(chosen.pos),"to_node":best}

func guard_fight() -> bool:
	scenario = "R5 " + tactic
	for i in 1850:
		if s.mission.status!="active": break
		var here: Vector3 = s.room.get_node("Cleaner").position
		var stand := Vector3(-1.7,0,4.8)
		if tactic=="node_failure": stand = Vector3(-4,0,6)
		var move := Vector2(stand.x-here.x,stand.z-here.z)
		var target := attack_target()
		var incoming := intercept_target() if tactic in ["intercept","mixed"] else {}
		var pulse: bool = not incoming.is_empty() and incoming.distance<=3.9 and incoming.to_node<=3.3 and s.logic_seconds>=s.resources.pulse_ready and s.resources.energy>=30
		var aim := Vector3.ZERO
		var fire := false
		if not target.is_empty():
			aim = s.combat.targets[target].point
			fire = true
		elif not incoming.is_empty() and incoming.to_node>0.9 and incoming.to_node<7.0:
			aim = incoming.aim
			fire = true
		await tick(move,aim,fire,false,pulse)
	if tactic in ["node_failure","player_failure"]:
		var reason := "node_destroyed" if tactic=="node_failure" else "player_dead"
		return check("指定失败来自真实接触 "+reason,s.mission.status=="failure" and flow.failure_reason()==reason
			and (s.mission.integrity==0 and s.combat.hp>0 if tactic=="node_failure" else s.combat.hp==0 and s.mission.integrity>0),where())
	var ok: bool = s.mission.status=="success" and s.combat.hp>0 and s.mission.integrity>0 and absf(s.mission.terminal_at-entered_at-30.0)<0.000001
	if not check("守护满 30 秒成功",ok,[where(),s.mission.integrity,s.mission.reason]): return false
	if tactic=="kill":
		check("所有实际生成者均提前消灭",live_count()==0,where())
	else:
		check("留敌至时限仍合法成功",live_count()>0,where())
	return check("成功即撤销供能、后续预约及威胁",s.deployment.pending.is_empty() and s.deployment.actors.keys().all(func(id): return s.combat.targets[id].hp<=0)
		and s.combat.shots.is_empty() and not s.mission.supply_active,where())

func next_boundary() -> bool:
	var before: Dictionary = flow.slot_info()
	if not await walk(Vector2(-2,-28.5)) or not await walk(Vector2(0,-29.25)): return false
	if not await walk(Vector2(0,-33.8)): return false
	key(KEY_E)
	await tick()
	return check("守护成功后实走 LINK-05，保留后续检查点及 R6 边界",s.card==&"LINK-05" and
		s.grid.room_terminal("R5")=="success" and s.grid.room_terminal("R6")=="active"
		and before==flow.slot_info() and ui.page=="" and not flow.victory_locked,where())

func play() -> bool:
	var args := OS.get_cmdline_user_args()
	guard_route = args[3] if args.size()>3 else mode
	flow.guard_expanded = not guard_route.begins_with("five_")
	var skip := guard_route=="skip_death"
	route_name = "shield" if skip else "suppress"
	tactic = "node_failure" if guard_route=="node_retry" else "player_failure" if skip else guard_route.get_slice("_",1)
	if not await teaching() or not await checkpoint() or not await transfer(): return false
	if not await r1(false) or not await r2("zero") or not await prepare_r3(): return false
	if not await approach_rest(true) or not await cp_choice(skip) or not await p02(): return false
	if not check("未领 F 的实际入战生命",s.combat.hp==(1 if skip else 3) and s.combat.max_hp==5,where()): return false
	if not await r4_to_guard() or not await guard_fight(): return false
	if tactic in ["player_failure","node_failure"]:
		var expected := "CP-01" if skip else "CP-02"
		if not check("真实失败窗口指向当前有效档",ui.page=="failure" and flow.slot_info().snapshot.checkpoint==expected,[where(),expected]): return false
		if not press_button("重新执行"): return false
		observe_room()
		if not await reload_and_verify(): return false
		if skip: return true
		tactic = "kill"
		if not await r4_to_guard() or not await guard_fight(): return false
	return await next_boundary()
