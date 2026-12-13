extends "res://tools/p4_g_r01/route.gd"

const MAIN := ["T1","T2","R1","R2","R3","R4","R5","R6","B"]
var visited := {}
var transports := []
var scan_cycles := {}
var lock_sample := {}
var attempt := 0


func read_scan(event: Dictionary) -> void:
	if event.type!="boss_action":
		return
	if event.module=="lock":
		var player: Node3D = s.room.get_node("Cleaner")
		lock_sample = {"at":event.time,"position":player.position,"direction":event.direction,
			"paths":event.paths.duplicate(),"before_hp":s.combat.hp,"attempt":attempt}
	elif event.module=="B05":
		var identity := [attempt,event.cycle]
		var cycle: Dictionary = scan_cycles.get_or_add(identity,{"lock":lock_sample.duplicate(true),"rounds":[]})
		var player: Node3D = s.room.get_node("Cleaner")
		var births := []
		for id: int in event.shots:
			var bullet: Dictionary = s.combat.shots[id]
			births.append([id,bullet.kind,bullet.speed,bullet.origin,bullet.dir])
		cycle.rounds.append({"at":event.time,"player":player.position,"hp":s.combat.hp,"shots":births})
		note("integrated_b05",cycle.rounds.back())


func combat_event(event: Dictionary) -> void:
	super.combat_event(event)
	if s.card==&"B":
		read_scan(event)


func connect_main() -> void:
	watch_saves()
	flow.resolved.connect(func(kind,_gen,_at,detail):
		if kind in [&"victory_locked",&"final_root_released",&"completion_recorded"]:
			var key := str(kind)
			terminal_events[key]=terminal_events.get(key,0)+1
		elif kind==&"transfer_arrival":
			transports.append(detail.portal))


func record() -> void:
	super.record()
	visited[str(s.card)] = true


func campaign_entry() -> bool:
	if not check("正式空槽从 T1 开始",flow.slot_info().state=="empty" and s.card==&"T1" and ui.page.is_empty(),where()):
		return false
	return await teaching() and await checkpoint()


func through_data(omit_optional: bool) -> bool:
	if not await transfer() or not await r1(false) or not await r2("zero") or not await prepare_r3() or not await approach_rest(true):
		return false
	if not check("R3 四区条件与源净化实际交接",not s.grid.infected("R3.S") and s.grid.room_terminal("R3")=="success"
			and is_equal_approx(s.grid.progress("R3"),0.8) and s.grid.function_state("CP-02")=="ready",where()):
		return false
	if not await walk(Vector2(0,-69)) or not await choice("CP-02",omit_optional):
		return false
	return await p02()


func through_process(omit_optional: bool, restore_third: bool) -> bool:
	if not await approach_guard(true) or not await fight_waves():
		return false
	if not omit_optional and not await branch(true):
		return false
	if not await cp03_approach(omit_optional):
		return false
	var initial_hp: int = s.combat.hp
	if restore_third:
		if not await death_retry("CP-03"):
			return false
		if not check("已保存 F 权益与第六格随真实死亡恢复",s.combat.max_hp==6 and s.grid.function_state("Capacity")=="spent"
				and flow.slot_info().snapshot.world.spent.has("Capacity") and s.grid.room_terminal("R5-S")=="success",where()):
			return false
	var choice_state := "skipped" if omit_optional else "active"
	if not check("七敌 R6 实际入场与全程选择",s.combat.hp>0 and live_count()==7 and s.combat.max_hp==(5 if omit_optional else 6)
			and s.grid.function_state("CP-02")==choice_state and s.grid.function_state("CP-03")==choice_state
			and s.grid.function_state("Capacity")==("locked" if omit_optional else "spent"),[initial_hp,where()]):
		return false
	return await R6Driver.fight(self,0 if omit_optional else 2,not omit_optional) and await portal()


func validate_burst() -> bool:
	var complete: Array = scan_cycles.values().filter(func(c):return c.rounds.size()==11)
	var escaped := 0
	for c: Dictionary in complete:
		var lock: Dictionary = c.lock
		var first: Dictionary = c.rounds[0]
		var direction: Vector3 = lock.direction
		# CombatWorld._spawn normalizes every horizontal heading. A second
		# normalization can change a float component even on a locked unit ray.
		var flight := direction.normalized()
		var delta: Vector3 = first.player-lock.position
		var cross := absf(delta.dot(direction.rotated(Vector3.UP,PI/2)))
		if cross>0.8 and first.hp==lock.before_hp:
			escaped += 1
		for i in c.rounds.size():
			var round: Dictionary = c.rounds[i]
			if not check("正式 B05 锁线后第 %02d 轮保持实际参数"%i,
					absf(round.at-lock.at-1.2-0.032*i)<1e-8 and round.shots.size()==3
					and direction.y==0.0 and direction.is_normalized()
					and round.shots.all(func(a):return a[2]==30.0 and a[4]==flight)
					and [round.shots[0][3],round.shots[1][3],round.shots[2][3]]==lock.paths
					and [round.shots[0][1],round.shots[1][1],round.shots[2][1]]==["y","n","y"],round):
				return false
	return check("正式整战完成 33 弹实发且锁线后实际横移躲避",not complete.is_empty() and escaped>0,
		{"complete_cycles":complete.size(),"lock_to_first_clear":escaped})


func verify_completed(omit_optional: bool) -> bool:
	var disk: Dictionary = flow.slot_info()
	var expected: int = 3 if omit_optional else 5
	var before := state_before_save()
	key(KEY_E)
	await tick(Vector2.UP,Vector3.FORWARD,true,true,true)
	var zones: Dictionary = disk.snapshot.world.zones
	var terminals: Dictionary = disk.snapshot.world.terminals
	if not check("四区九房、三次单向传输及唯一胜利",
			visited.has_all(MAIN) and visited.has_all(["STORY","LINK-02","LINK-03","REST","LINK-04","LINK-05","ACCESS"])
			and visited.has("R5-S")== (not omit_optional) and transports==["P-01","P-02","P-03"]
			and terminals.has_all(MAIN.slice(0,8)) and terminals.values().all(func(value):return value=="success")
			and s.mission.reason=="core_defeated" and s.boss.victory_earned(),
			[visited,transports,terminals]):
		return false
	if not check("完成档包括未加载房间，全根净化并清理威胁，完成页隔离输入",
		disk.state=="completed" and disk.generation==expected and flow.slot_info()==disk
		and zones.values().all(func(z):return not z.infected and z.remaining.is_empty())
		and disk.snapshot.world.spent.has("Capacity")== (not omit_optional)
		and disk.snapshot.world.checkpoints["CP-02"]==("skipped" if omit_optional else "active")
		and disk.snapshot.world.checkpoints["CP-03"]==("skipped" if omit_optional else "active")
		and s.combat.shots.is_empty() and s.deployment.pending.is_empty() and not s.resources.active and s.suspended
		and ui.page=="complete" and state_before_save()==before,[where(),disk]):
		return false
	var file := slot.path_join("commit-%016d"%int(disk.generation)).path_join("checkpoint.bin")
	return check("保存实际发布的完成档供独立复核",
		FileAccess.get_sha256(file)==disk.fingerprint
		and DirAccess.copy_absolute(file,folder.path_join("completed-%016d.bin"%int(disk.generation)))==OK,disk.fingerprint)


func play() -> bool:
	var args := OS.get_cmdline_user_args()
	var label: String = args[3] if args.size()>3 else mode
	if label=="retries":
		return await super.play()
	connect_main()
	var omit_optional := label=="omit"
	route_name = "shield" if omit_optional else "suppress"
	tactic = "kill"
	if not await campaign_entry() or not await through_data(omit_optional) or not await through_process(omit_optional,label=="all-retry"):
		return false
	attempt += 1
	var passed := await encounter(0) and validate_burst() and await verify_completed(omit_optional)
	var report := FileAccess.open(folder.path_join("campaign.json"),FileAccess.WRITE)
	report.store_line(JSON.stringify(encode({"route":label,"passed":passed,"visited":visited,"transports":transports,
		"saves":save_receipts,"skips":skip_receipts,"battle":milestones,"scan":scan_cycles.values(),
		"state":where(),"final":flow.slot_info()}),"  ",true,true))
	return passed
