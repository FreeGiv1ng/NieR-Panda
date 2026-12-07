extends "res://tools/p4_f_r01/route.gd"

const LockStore := preload("res://tools/p3_final/cp03_probe.gd").DirectoryLock
var checkpoint_receipts := []


func transaction_state() -> Dictionary:
	return {"slot":flow.slot_info(),"life":[s.combat.hp,s.combat.max_hp],"energy":s.resources.energy,
		"clock":s.logic_seconds,"generation":s.generation,"world":s.grid.snapshot(),
		"missions":flow._missions.duplicate(true),"eligible":flow._valid_choice(),"gates":flow.closed_gates.duplicate(),
		"modal":flow.modal,"page":ui.page,"commits":checkpoint_receipts.size(),"resets":abilities.get("checkpoint_reset",0)}


func choice(id: String, skip_it: bool) -> bool:
	if mode!="locks": return await super.choice(id,skip_it)
	if not await pulse_at(pos()): return false
	key(KEY_E)
	if not check("真实确认窗口 "+id,ui.page=="checkpoint" and flow._decision==id and flow._valid_choice(),where()): return false
	var before := transaction_state()
	var media := LockStore.new(slot)
	media.rendezvous=slot.get_base_dir()
	media.attempt=0 if id=="CP-02" else 1
	media.armed=true
	flow.store=media
	if not press_button("修复并记录"): return false
	var released := media.release_lock()
	var diag: Dictionary=media.last_write_failure.duplicate(true)
	var denied := transaction_state()
	if not check("真实最终发布拒绝保留既有检查点与当局 "+id,released and not media.timed_out and denied==before
			and diag.get("stage")=="publish_candidate" and diag.get("godot_error",OK)!=OK
			and diag.before==diag.after and diag.before.fingerprint==before.slot.fingerprint
			and diag.expected_generation==before.slot.generation+1 and diag.source_exists and not diag.target_exists
			and diag.cleanup.record_error==OK and diag.cleanup.directory_error!=OK and diag.cleanup.source_remains,
			[before,diag,denied]): return false
	media.armed=false
	if not press_button("修复并记录"): return false
	var after := transaction_state()
	return check("释放拒绝后同窗口重试一次提交并修复 "+id,after.slot.ok and after.slot.snapshot.version==2
		and after.slot.snapshot.checkpoint==id and after.slot.snapshot.inherited_capacity=="none" and after.slot.generation==before.slot.generation+1
		and after.commits==before.commits+1 and after.resets==before.resets+1 and before.energy<100 and after.energy==100
		and after.life[0]==mini(before.life[0]+2,before.life[1]) and after.modal=="" and after.page=="",after)


func check_mission_schema(snap: Dictionary) -> bool:
	var guard: Dictionary=snap.missions.R5
	if snap.version==1:
		for elapsed: float in [29.9,30.1]:
			var bad := snap.duplicate(true)
			bad.missions.R5.terminal_at=elapsed
			if not check("旧格式拒绝错误定时 "+str(elapsed),not flow.Schema.validate(bad),guard): return false
		var upgraded: Dictionary=flow._snapshot(snap.checkpoint,snap.hp,snap.energy,snap.world,false)
		if not check("旧版已成功守护可无损封装为新版候选",upgraded.version==2 and upgraded.inherited_timed_guard and flow.Schema.validate(upgraded)
			and upgraded.missions.R5==guard and upgraded.world==snap.world,upgraded): return false
		upgraded.inherited_timed_guard=false
		if not check("无旧定时来源不能将新波次伪装为30秒完成",not flow.Schema.validate(upgraded)): return false
		return check("真实旧版 CP03 定时成功",is_equal_approx(guard.terminal_at,30.0) and guard.reason=="guard_completed",guard)
	var wrong_source := snap.duplicate(true)
	wrong_source.inherited_timed_guard=true
	if not check("新波次不能携带旧定时来源",not flow.Schema.validate(wrong_source)): return false
	for fields: Array in [["wave_index",2],["wave_total",2],["deadline_left",0.0],["integrity",0],["guard_started_at",guard.terminal_at],["guard_started_at",INF]]:
		var bad := snap.duplicate(true)
		bad.missions.R5[fields[0]]=fields[1]
		if not check("新版拒绝不合法三波终态 "+str(fields),not flow.Schema.validate(bad)): return false
	if snap.missions.has("R5-S"):
		var bad := snap.duplicate(true)
		bad.missions["R5-S"].wave_index=1
		if not check("双波支线缺最终波不可保存",not flow.Schema.validate(bad)): return false
		bad=snap.duplicate(true)
		bad.missions.erase("R5-S")
		bad.world.terminals.erase("R5-S")
		if not check("新局避免支线未成功先净化或超领",not flow.Schema.validate(bad)): return false
	return check("真实新档绝对终态及完整性",guard.reason=="guard_waves_completed" and guard.wave_index==3 and guard.wave_total==3
		and guard.terminal_at>guard.guard_started_at and guard.deadline_left==-1 and guard.integrity>0,guard)


func read_and_resume(label: String, fingerprint: String) -> bool:
	var disk: Dictionary=flow.slot_info()
	if not check("新进程核对原二进制散列",disk.ok and disk.fingerprint==fingerprint,disk): return false
	if not press_button("继续游戏"): return false
	observe_room()
	var snap: Dictionary=disk.snapshot
	if not check("从磁盘重建实际生命周期",s.combat.hp==snap.hp and s.combat.max_hp==snap.max_hp and s.resources.energy==100
		and s.grid.snapshot()==snap.world and not s.suspended and s.side_capacity and s.grid.side_capacity,where()): return false
	if label.begins_with("denied-"):
		var expected := "CP-01" if label=="denied-1" else "CP-02"
		return check("被拒瞬间保全的原提交可在独立进程恢复",snap.checkpoint==expected and snap.version==2 and snap.max_hp==5
			and s.grid.function_state("Capacity")=="locked" and s.grid.room_terminal("R5-S")=="active",snap)
	if snap.checkpoint=="CP-02":
		var inherited := "claimed" if snap.max_hp==6 else "cleansed"
		if not check("旧版CP02保留已领取或已净化，REST无F实体",
			flow._inherited_capacity==inherited and not s.grid.infected("REST.F") and s.grid.function_state("Capacity")==("spent" if snap.max_hp==6 else "locked")
			and not s.infection_view.functions.has("Capacity") and not s.infection_view.functions.has("F"),[snap,where()]): return false
		route_name="suppress"
		tactic="kill"
		if not await p02() or not await approach_guard(true) or not await fight_waves(): return false
		if not await cp03_approach(false): return false
		var next: Dictionary=flow.slot_info().snapshot
		return check("旧CP02推进新三波，正式新CP03记录继承来源",next.version==2 and next.inherited_capacity==inherited
			and next.max_hp==snap.max_hp and not next.missions.has("R5-S") and next.missions.R5.wave_index==3,next)
	if not check_mission_schema(snap) or not await walk(Vector2(0,-29.7)): return false
	var guard: Dictionary=snap.missions.R5
	if not check("新进程回访已成功的 R5",s.card==&"R5" and s.mission.status=="success" and s.mission.reason==guard.reason
		and not s.mission.guard_running() and not s.mission.supply_active and not s.deployment and s.mission.terminal_at==guard.terminal_at
		and s.mission.integrity==guard.integrity,[guard,where()]): return false
	var cleared: bool=snap.missions.has("R5-S")
	if not check("跨进程区分未清剿、已清未领、已领",s.grid.room_terminal("R5-S")==("success" if cleared else "active")
		and s.grid.function_state("Capacity")==("spent" if snap.max_hp==6 else "ready" if cleared else "locked"),where()): return false
	if not await walk(Vector2(0,-22)) or not await walk(Vector2(18,-22)): return false
	if cleared:
		if not check("已成功支线复访不部署",s.card==&"R5-S" and s.mission.status=="success" and not s.deployment
			and s.mission.wave_index==2 and s.mission.wave_total==2,where()): return false
	else:
		if not await walk(Vector2(19.4,-22)) or not await fight_waves(): return false
	if not await pulse_at(BRANCH_CENTER+Vector2(-2,0)): return false
	var hp: int=s.combat.hp
	var cap: int=s.combat.max_hp
	if not await walk(BRANCH_CENTER+Vector2(3,0)): return false
	if not check("实际进入奖励半径仅首次加一，旧版已领同样防重",s.combat.hp==mini(6,hp+int(cap==5)) and s.combat.max_hp==6
			and s.grid.function_state("Capacity")=="spent",[hp,cap,where()]): return false
	if not await walk(Vector2(15.5,-22)) or not await walk(Vector2(0,-22)) or not await walk(Vector2(0,-32)) or not await enter_r6(): return false
	if not await death_retry("CP-03"): return false
	return check("实际死亡回滚新领取、保留已保存领取与支线终态",s.combat.max_hp==snap.max_hp and s.grid.room_terminal("R5-S")==("success" if cleared else "active")
			and s.grid.function_state("Capacity")==("spent" if snap.max_hp==6 else "ready" if cleared else "locked") and flow.slot_info().fingerprint==fingerprint,where())


func play() -> bool:
	flow.resolved.connect(func(kind,_generation,_at,detail):
		if kind==&"checkpoint_committed": checkpoint_receipts.append(detail.duplicate(true)))
	var args := OS.get_cmdline_user_args()
	if mode=="readback": return await read_and_resume(args[3],args[4])
	return await super.play()
