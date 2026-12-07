extends SceneTree

## Isolated spatial and contact fixtures. Initial player poses, a directed
## paid projectile, and the independent lethal contact are test inputs.
## Navigation and the continuous player-input route are exercised separately.
const Space := preload("res://scripts/levels/p4_b_space.gd")
const Cards := preload("res://scripts/levels/p4_b_cards.gd")
const Spec := preload("res://scripts/recovery/recovery_space.gd")
const Session := preload("res://scripts/core/game_session.gd")
const World := preload("res://scripts/world/infection_world.gd")
const T := preload("res://scripts/combat/tuning.gd")
const STEP := 1.0/60.0
var s: Session
var player
var label := ""
var results := {"checks":[], "events":[], "failures":[]}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, name: String, sample: Variant = null) -> void:
	results.checks.append({"case":label,"check":name,"ok":ok,"sample":sample})
	if not ok:
		results.failures.append(label + ": " + name)


func open_room(id: String, at: Vector3, grid: World = null, hp := 5) -> void:
	var spec := Spec.new()
	spec.card = StringName(id)
	var ok := s.replace_room(spec, 17, grid if grid != null else World.new(), hp, 5, 100.0, at, Space.create(spec))
	assert(ok)
	s.set_physics_process(false)
	player = s.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	s.combat.resolved.connect(func(event):
		results.events.append({"case":label,"card":id,"event":event.duplicate(true)}))
	s.room.sync_space(s.grid, s.logic_seconds)
	await physics_frame


func step(move := Vector2.ZERO, dash := false, pulse := false) -> void:
	player.set_replay_input(move, Vector2(960,540), true, false, dash, pulse)
	s._physics_process(STEP)


func shoot(origin: Vector3, dir: Vector3) -> void:
	var now := s.logic_seconds
	var id := s.combat.spawn_paid_player(origin + Vector3.UP*T.SHOT_HEIGHT, dir, now,
		func() -> bool: return s.resources.request("shot",now))
	assert(id > 0)


func deploy() -> void:
	var roster := Cards.roster(str(s.card))
	var ok := s.deploy_enemies(roster)
	check(ok and s.mission.roster_sealed and s.mission.required.size() == roster.size(),
		"安全部署且全部必要目标登记",s.mission.required.keys())
	for row: Dictionary in roster:
		if ok:
			var target: Dictionary = s.combat.targets[row.key]
			check(target.hp == Cards.HEALTH[row.kind] and target.pose.origin == row.point,
				row.key + " 配置生命及实际点位", [target.hp,target.pose.origin])


# Directed finite-speed shots resolve through the paid spawn path, the live
# mesh/circle contact solver and the ordinary target ledger.
func clear_enemies() -> void:
	for key: String in s.mission.required:
		for _hit in s.combat.targets[key].hp:
			var pose: Transform3D = s.combat.targets[key].pose
			var rear := pose.basis.z
			shoot(pose.origin + rear, -rear)
			for _tick in 6:
				step()


func wall_coordinate(from: Vector3, direction: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP*0.7, from + Vector3.UP*0.7 + direction*80, 1,
		[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("position",Vector3.INF)


func geometry() -> void:
	for id: String in ["T1","T2","STORY","R1","R2"]:
		label = "空间 " + id
		var spec := Spec.new()
		spec.card = StringName(id)
		await open_room(id,spec.start_position())
		var room = s.room
		room.set_gates({"T1":true,"T2":true,"T2_ENTRY":true,"STORY_ENTRY":true,
			"R1":true,"R2":true,"R2_ENTRY":true})
		await physics_frame
		var hx := absf(wall_coordinate(Vector3.ZERO,Vector3.RIGHT).x)
		var hz := absf(wall_coordinate(Vector3.ZERO,Vector3.FORWARD).z)
		var size: Vector2i = {"T1":Vector2i(15,13),"T2":Vector2i(15,13),"STORY":Vector2i(11,9),
			"R1":Vector2i(21,17),"R2":Vector2i(21,17)}[id]
		check(is_equal_approx(hx*2,size.x) and is_equal_approx(hz*2,size.y),
			"由实际碰撞表面量得净尺寸",[hx*2,hz*2])
		check(absf(room.camera.rotation_degrees.x+68)<0.001 and absf(room.camera.fov-34.5)<0.001,
			"固定透视角度及视场",[room.camera.rotation_degrees.x,room.camera.fov])
		if id != "STORY":
			deploy()
	for row: Array in [["T1",-8.0],["T2",-8.0],["LINK-02",0.0],["LINK-03",0.0]]:
		label = "走廊 " + str(row[0])
		var start := Vector3(0,0,row[1])
		await open_room(row[0],start)
		s.room.set_gates({})
		await physics_frame
		var east := wall_coordinate(start,Vector3.RIGHT)
		var west := wall_coordinate(start,Vector3.LEFT)
		var has_bay: bool = str(row[0]).begins_with("LINK")
		check(absf(east.x-1.5)<0.001 and absf(west.x-(-4.5 if has_bay else -1.5))<0.001,
			"三格主廊与侧舱实测横断面",[west,east])
		if has_bay:
			var bay := Vector3(-3,0,0)
			check(absf(wall_coordinate(bay,Vector3.FORWARD).z+1.5)<0.001
				and absf(wall_coordinate(bay,Vector3.BACK).z-1.5)<0.001,
				"侧舱纵深实测三格")
			for _tick in 25:
				step(Vector2.LEFT)
			check(player.position.x < -2.4,"CLEANER 可连续走入侧舱",player.position)
		if row[0] == "LINK-03":
			var end := wall_coordinate(Vector3.ZERO,Vector3.FORWARD)
			check(absf(end.z+2.5)<0.001,"P4-B 末端位于区域 Z=-35.5",end)
	# Dash reaches a closed physical threshold, then a regular walk traverses
	# that same threshold and the next room's doorway without a room-load key.
	label = "T1 封锁与解除"
	await open_room("T1",Vector3(0,0,-5))
	s.room.set_gates({"T1":true})
	await physics_frame
	step(Vector2.UP,true)
	for _tick in 18:
		step(Vector2.UP)
	check(absf(player.position.z+6.07)<0.02,"付费闪避不能穿过封锁门槛",player.position)
	s.room.set_gates({})
	s.room.sync_space(s.grid,s.logic_seconds)
	var door := s.room.get_node("Gates/T1")
	check(door.visible and door.get_child_count()==6 and s.room.get_node("GateBarrier/T1").disabled,
		"门解锁即解除物理阻挡，冻结分解效果从三块门开始")
	await physics_frame
	for _tick in 47:
		step(Vector2.UP)
		s.room.sync_space(s.grid,s.logic_seconds)
	check(not door.visible and door.get_child_count()==3,"0.30 秒后残片回收")
	check(player.position.z < -11,"解锁后同一物理空间连续越过两端门槛",player.position)
	var spec := Spec.new()
	spec.card = &"T2"
	s.room.sync_space(s.grid,0)
	var before: Vector3 = s.room.camera.position
	var aimed: Vector3 = player.aim_point
	s.room.reframe(spec,Vector3.BACK*17)
	player.reframe(Vector3.BACK*17)
	s.room.sync_space(s.grid,0)
	check(before.is_equal_approx(s.room.camera.position - Vector3.BACK*17),
		"坐标重设前后相机在区域坐标中连续",[before,s.room.camera.position])
	check(player.pointer_valid and aimed.is_equal_approx(player.aim_point-Vector3.BACK*17),
		"同一窗口坐标在移动相机与换帧后仍投向同一地面点",[aimed,player.aim_point])


func floor_and_parts() -> void:
	label = "R2 地面与闪避"
	await open_room("R2",Vector3(-4,0,0))
	step()
	check(s.combat.hp == 4,"伤害格直接生效",s.combat.hp)
	await open_room("R2",Vector3(-4,0,0))
	step(Vector2.RIGHT,true)
	check(s.combat.hp == 5 and player.dash_until > 0,"同刻付费闪避免伤",[s.combat.hp,s.resources.energy])
	await open_room("R2",Vector3(4,0,1))
	step(Vector2.RIGHT)
	check(is_equal_approx(player.response_scale,0.45) and absf(player.velocity.x-0.36)<0.001,
		"实际惯性地面改变普通加速度",[player.response_scale,player.velocity])
	await open_room("R2",Vector3(4,0,1))
	step(Vector2.RIGHT,true)
	check(absf(player.motion_velocity.x-T.DASH_SPEED)<0.01,"惯性地面保留闪避速度",player.motion_velocity)
	label = "R2 部位及伤害"
	await open_room("R2",Vector3(-1,0,6))
	deploy()
	var key := "R2.N04-S"
	var pose: Transform3D = s.combat.targets[key].pose
	shoot(pose.origin-pose.basis.z*1.15,pose.basis.z)
	for _tick in 5:
		step()
	check(s.combat.targets[key].hp == 1 and has_event("target_hit","part","white"),
		"实际命中白锥仍有 1 HP",s.combat.targets[key].hp)
	clear_enemies()
	check(s.mission.status == "success" and s.combat.targets[key].hp == 0
		and has_event("target_hit","target",key,"part","black"),"一次有效黑体受击并完成零净化歼灭")


func has_event(kind: String, k1: String, v1: Variant, k2 := "", v2: Variant = null) -> bool:
	for row: Dictionary in results.events:
		if row["case"] == label and row.event.type == kind and row.event.get(k1) == v1 and (k2 == "" or row.event.get(k2) == v2):
			return true
	return false


func file_and_lethal_contact() -> void:
	label = "R1 最后一锚与致死同刻"
	await open_room("R1",Vector3(2,0,-3))
	deploy()
	step(Vector2.ZERO,false,true)
	clear_enemies()
	check(s.grid.is_clean("R1","B") and s.grid.is_clean("R1","C") and not s.grid.is_clean("R1","A")
		and s.mission.status == "active","歼灭并递归净化 B/C 后只缺 A")
	while player.position.x > -3.0:
		step(Vector2.LEFT)
	while s.logic_seconds < 2.9:
		step()
	var now := s.logic_seconds
	s.combat.spawn_shot("n",player.position+Vector3.UP*T.SHOT_HEIGHT,Vector3.BACK,now,0,s.combat.hp)
	step(Vector2.ZERO,false,true)
	check(s.grid.is_clean("R1","A") and s.combat.failed and s.mission.status=="failure"
		and has_event("mission_terminal","time",now,"status","failure"),"真实净化满足最后锚点与同刻命中优先失败",
		[now,s.mission.export_state(now),s.combat.hp])


func reward(hub: String, room: String, link: String) -> void:
	label = hub + " 净化、边界与满血"
	var point := Vector3(-3,0,-7.8)
	await open_room(room,point)
	deploy()
	step(Vector2.ZERO,false,true)
	check(s.grid.function_state(hub) == "conditional","5 格走廊的修复舱可从上游提前净化",
		[s.grid.function_state(hub),player.position])
	clear_enemies()
	if room == "R1":
		# With all enemies gone, approach both real file anchors and pay each pulse.
		for target: Vector3 in [Vector3(-4,0,1),Vector3(5,0,-3)]:
			while player.position.distance_to(target) > 2.1:
				var direction: Vector3 = target - player.position
				step(Vector2(direction.x,direction.z))
			while s.logic_seconds < s.resources.pulse_ready or s.resources.energy < T.PULSE_COST:
				step()
			step(Vector2.ZERO,false,true)
			step()
	check(s.mission.status=="success" and s.grid.function_state(hub)=="ready","实际完成上游任务后才可领取")
	var grid := s.grid
	var boundary := Vector3(-1.9,0,0)
	await open_room(link,boundary,grid,5)
	step()
	check(s.grid.function_state(hub)=="ready" and s.combat.hp==5,"1.1 处满血保留奖励")
	await open_room(link,Vector3(-1.899,0,0),grid,3)
	step()
	check(s.grid.function_state(hub)=="ready" and s.combat.hp==3,"1.101 处不消耗")
	await open_room(link,boundary,grid,3)
	step()
	step()
	check(s.grid.function_state(hub)=="spent" and s.combat.hp==4,"1.1 边界自动 +1 且停留不重复",
		[s.combat.hp,s.grid.function_state(hub)])


func run() -> void:
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	s = Session.new()
	root.add_child(s)
	await geometry()
	await floor_and_parts()
	await file_and_lethal_contact()
	await reward("H-01","R1","LINK-02")
	await reward("H-02","R2","LINK-03")
	s.free()
	results.engine = Engine.get_version_info().string
	var out := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	out.store_string(JSON.stringify(results,"  ",true,true)+"\n")
	out.close()
	print("P4-B space/contact: ",results.checks.size()," checks, failures=",results.failures)
	quit(0 if results.failures.is_empty() else 1)
