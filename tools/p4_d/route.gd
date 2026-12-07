extends "res://tools/p4_c/route.gd"

const SOURCE := "R4.S-V01"
const CORE := "R4.S-V02"
const GUN := "R4.N01"
var prior_slot := {}

func window_sampler_script() -> Script:
	return preload("res://tools/p4_d/window_sampler.gd")

func record() -> void:
	super.record()
	if journal and s.card in [&"REST", &"R4", &"LINK-04"]:
		var player = s.room.get_node("Cleaner")
		note("process_state", {"p02":s.grid.access_ready("P-02"),"cp02":s.grid.function_state("CP-02"),
			"slot":flow._owned_fingerprint,"h03":s.grid.function_state("H-03"),"aim":player.aim_point,
			"pointer_valid":player.pointer_valid,"camera_sector":s.room._camera_view,"fov":s.room.camera.fov})

func shoot_actor(id: String) -> bool:
	for i in 650:
		if flow.failure_reason() != "" or not s.combat.targets.has(id): break
		if s.combat.targets[id].hp <= 0: return true
		await tick(Vector2.ZERO, s.combat.targets[id].point, true)
	return check("射击实际目标 " + id, false, where())

func approach_rest(wounded: bool) -> bool:
	scenario = "R3 / REST"
	for id in ["R3.N04","R3.N03-R","R3.N03"]:
		if not await shoot_actor(id): return false
	if wounded:
		for i in 660:
			if s.combat.hp <= 1: break
			await tick()
		if not check("R3 真实受击降至 1 HP",s.combat.hp==1,where()): return false
	if not await shoot_actor("R3.N01"): return false
	if not await pulse_at(Vector2(0,-50)) or not await pulse_at(Vector2(6,-43)): return false
	await idle(2)
	if not check("R3 正式四敌全灭且净化达标",s.mission.status=="success" and s.mission.progress()>=80,where()): return false
	if not await walk(Vector2(0,-54.5)) or not await walk(Vector2(0,-62)): return false
	return check("进入 REST 安全区",s.card==&"REST" and flow.phase=="passage" and live_count()==0,where())

func return_trip() -> bool:
	if not await walk(Vector2(0,-58)): return false
	check("回返 R3 保持成功并停止威胁与传播",s.card==&"R3" and flow.phase=="clear" and live_count()==0 and not s.grid.source_active("R3"),where())
	return await walk(Vector2(0,-63))

func cp_choice(skip_it: bool) -> bool:
	scenario = "REST / CP-02"
	if not await return_trip(): return false
	if not await pulse_at(Vector2(-2,-67)) or not await walk(Vector2(3,-67)): return false
	check("预留文件及容量无实际奖励",s.combat.max_hp==5 and s.grid.infected("REST.F") and not s.grid.snapshot().spent.has("Capacity"),where())
	prior_slot = flow.slot_info()
	if not await walk(Vector2(0,-71)): return false
	key(KEY_E)
	await tick()
	check("路过检查点及直接操作 P-02 不开门",s.card==&"REST" and flow.phase=="passage" and ui.page=="" and not s.grid.access_ready("P-02"),where())
	if not await walk(Vector2(0,-69)): return false
	key(KEY_E)
	check("CP-02 主动打开，列出 CP-01、当前和预计生命",ui.page=="checkpoint" and "CP-01" in ui._body.text and "跳过" in ui._body.text,ui._body.text)
	key(KEY_ESCAPE)
	await tick()
	check("取消保留档和选择",ui.page=="" and flow.can_checkpoint()=="CP-02" and prior_slot.fingerprint==flow.slot_info().fingerprint,where())
	key(KEY_E)
	var before_hp: int = s.combat.hp
	var before_energy: float = s.resources.energy
	if not press_button("跳过此点" if skip_it else "修复并记录"): return false
	var saved: Dictionary = flow.slot_info()
	note("checkpoint_decision",saved)
	if skip_it:
		check("明确跳过保持旧代次、档、生命与余额",saved==prior_slot and s.combat.hp==before_hp and s.resources.energy==before_energy and s.grid.function_state("CP-02")=="skipped",[before_hp,s.combat.hp,saved.generation])
	else:
		check("确认后新一代 CP-02 对应实际修复值",saved.generation==prior_slot.generation+1 and saved.fingerprint!=prior_slot.fingerprint and saved.snapshot.checkpoint=="CP-02" and saved.snapshot.hp==mini(before_hp+2,5) and s.combat.hp==saved.snapshot.hp and s.resources.energy==100,[before_hp,s.combat.hp,saved.generation])
	if not check("选择后不可重复领取且 P-02 就绪",flow.can_checkpoint()=="" and s.grid.access_ready("P-02"),where()): return false
	return await return_trip()

func p02() -> bool:
	scenario = "P-02"
	if not await walk(Vector2(0,-71)): return false
	var slot_before: Dictionary = flow.slot_info()
	var old_hp: int = s.combat.hp
	var old_energy: float = s.resources.energy
	var world_before: Dictionary = s.grid.snapshot()
	var old_gen: int = s.generation
	var old_room: WeakRef = weakref(s.room)
	var old_combat: WeakRef = weakref(s.combat)
	var account = s.resources
	key(KEY_E)
	check("P-02 抽离时锁定输入",flow.phase=="extract" and s.suspended,where())
	for i in 100:
		if flow.phase=="reconstruct": break
		await tick()
	check("真实重组建立 PROCESS 并交接原余额",s.card==&"R4" and s.room.sector=="PROCESS" and flow.phase=="reconstruct" and s.suspended and s.combat.hp==old_hp and s.resources.energy==old_energy and s.grid.snapshot()==world_before,where())
	check("单向替换释放 DATA 与旧账户",s.generation==old_gen+1 and old_room.get_ref()==null and old_combat.get_ref()==null and not account.active and flow.slot_info()==slot_before,where())
	for i in 100:
		if flow.phase=="battle": break
		await tick()
	return verify_r4_entry()

func verify_r4_entry() -> bool:
	return check("R4 重组后恢复控制，部署三名必要敌人",flow.phase=="battle" and not s.suspended and live_count()==3 and s.mission.required.size()==3 and s.combat.targets[SOURCE].hp==5 and s.combat.targets[CORE].hp==5 and s.combat.targets[GUN].hp==1 and s.deployment.room_count==0,where())

func fight_r4() -> bool:
	scenario = "R4 " + route_name
	var tactic := route_name
	if tactic=="suppress":
		if not await shoot_actor(SOURCE): return false
		check("抢杀复制源时为零复制",s.deployment.room_count==0 and s.deployment.pending.is_empty(),s.deployment.snapshot())
		if not await shoot_actor(CORE) or not await shoot_actor(GUN): return false
	else:
		if tactic=="budget":
			for i in 90:
				if hits.get(GUN+"/0",0)>0: break
				await tick(Vector2.ZERO,s.combat.targets[GUN].point,true)
			check("受护射手拦截真实白弹并保持 1 HP",hits.get(GUN+"/0",0)>0 and s.combat.targets[GUN].hp==1,where())
		if not await shoot_actor(CORE) or not await shoot_actor(GUN): return false
		var expected := 1 if tactic=="shield" else 2
		for i in 480:
			if s.deployment.room_count>=expected or flow.failure_reason()!="": break
			await tick()
		if tactic=="budget":
			check("两子代同时在场且已登记",s.deployment.sources[SOURCE].children.size()==2 and s.mission.required.size()==5,s.deployment.snapshot())
			# Move off the first pursuer's line to the source before opening fire.
			if not await walk(Vector2(0,-4)): return false
		if not await shoot_actor(SOURCE): return false
		var children: Array = s.deployment.sources[SOURCE].children.keys()
		check("清除核心、射手、源后，存活必要子代继续阻止开门",children.size()==expected and s.mission.status=="active" and flow.closed_gates.R4 and s.deployment.room_count==expected,[s.mission.required,s.deployment.snapshot()])
		for child: String in children:
			if not await shoot_actor(child): return false
	await idle(2)
	var count_expected := {"suppress":0,"shield":1,"budget":2}
	if not check("全名单清空后锁定成功，取消威胁并开放出口",s.mission.status=="success" and s.combat.hp>0 and s.combat.shots.is_empty() and s.deployment.pending.is_empty() and not flow.closed_gates.R4 and s.deployment.room_count==count_expected[tactic] and s.mission.required.size()==3+count_expected[tactic],[where(),s.deployment.snapshot()]): return false
	var terminal: float = s.mission.terminal_at
	await idle(195)
	check("终态时间唯一且无后续生成",s.mission.terminal_at==terminal and s.deployment.room_count==count_expected[tactic] and live_count()==0,where())
	return true

func bay() -> bool:
	scenario = "H-03 / R5 approach"
	var old_slot: Dictionary = flow.slot_info()
	var hp_before: int = s.combat.hp
	if not await walk(Vector2(0,-6.5)) or not await pulse_at(Vector2(0,-11)): return false
	if not await walk(Vector2(-3,-11)): return false
	check("H-03 以实际入舱生命决定领取",s.combat.hp==mini(5,hp_before+1) and (s.grid.function_state("H-03")=="spent")==(hp_before<5),[where(),hp_before,s.grid.function_state("H-03")])
	if not await walk(Vector2(0,-11)) or not await walk(Vector2(-3,-11)) or not await walk(Vector2(0,-11)): return false
	if not await walk(Vector2(0,-7.5)): return false
	check("R4 已清回返无重新部署",s.card==&"R4" and s.mission.status=="success" and live_count()==0,where())
	if not await walk(Vector2(0,-12.9)): return false
	return check("抵达未来 R5 净边界且无额外任务或存档",s.card==&"LINK-04" and flow.phase=="boundary" and not flow.victory_locked and s.grid.room_terminal("R5")=="active" and flow.slot_info()==old_slot and s.combat.hp==mini(5,hp_before+1),where())

func reload_and_verify() -> bool:
	var saved: Dictionary = flow.slot_info()
	var snap: Dictionary = saved.snapshot
	if not check("恢复实际快照、旧威胁退出",str(s.card)==snap.room and s.grid.snapshot()==snap.world and s.combat.hp==snap.hp and s.resources.energy==snap.energy and s.deployment==null and s.combat.shots.is_empty() and not s.suspended,[where(),saved.fingerprint,saved.generation]): return false
	if s.card==&"REST":
		check("CP-02 恢复后 R1～R3 仍已清、H-03 与 R4 回滚",["R1","R2","R3"].all(func(k): return s.grid.room_terminal(k)=="success") and s.grid.infected("LINK-04.H-03") and s.grid.room_terminal("R4")=="active" and flow.phase=="passage",where())
		if not await p02(): return false
		return check("通过 P-02 重新部署、预算及保护完整重建",s.deployment.room_count==0 and s.deployment.pending.is_empty() and s.combat.targets[GUN].protector==CORE and s.combat.targets[CORE].hp==5,where())
	return check("跳过后 CP-01 实际回滚上游与节点",s.card==&"STORY" and flow.phase=="passage" and not s.grid.access_ready("P-02") and s.grid.room_terminal("R3")=="active" and s.grid.infected("LINK-04.H-03"),where())

func die_and_retry() -> bool:
	scenario = "R4 real death"
	for i in 1900:
		if flow.failure_reason()!="": break
		await tick()
	if not check("R4 敌弹或子代真实致死",flow.failure_reason()=="player_dead" and ui.page=="failure" and s.mission.status=="failure",where()): return false
	if mode in ["window","screens"]:
		await RenderingServer.frame_post_draw
	if not press_button("重新执行"): return false
	observe_room()
	if mode in ["window","screens"]:
		await RenderingServer.frame_post_draw
	return await reload_and_verify()

func play() -> bool:
	var args := OS.get_cmdline_user_args()
	route_name = args[3] if args.size()>3 else mode
	if mode=="readback":
		if not press_button("继续游戏"): return false
		observe_room()
		note("reopened",flow.slot_info())
		return await reload_and_verify()
	if not await teaching() or not await checkpoint() or not await transfer(): return false
	if not await r1(false) or not await r2("zero") or not await prepare_r3(): return false
	var skip_it := route_name in ["shield","skip_failure"]
	if not await approach_rest(route_name!="budget") or not await cp_choice(skip_it) or not await p02(): return false
	check("未领 F 的真实入战生命",s.combat.max_hp==5 and (s.combat.hp==1 if skip_it else s.combat.hp==3 if route_name=="suppress" else true),where())
	if route_name=="skip_failure": return await die_and_retry()
	if not await fight_r4() or not await bay(): return false
	if route_name=="budget":
		key(KEY_ESCAPE)
		if not press_button("加载最近检查点") or not press_button("确认加载"): return false
		observe_room()
		if not await reload_and_verify(): return false
		return await die_and_retry()
	return true
