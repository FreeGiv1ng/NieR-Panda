extends "res://tools/p4_d/camera_space.gd"

## Spatial fixture with an already-cleared R4, one directed legal node shot,
## and a separate saved R5 success for inspecting its real exit geometry.
const Flow := preload("res://scripts/levels/p4_b_flow.gd")
const Vitals := preload("res://scripts/player/vitals.gd")
const Entity := preload("res://assets/functions/entity.gd")
var flow: Flow
var hud: Vitals
var folder := ""
var steps: FileAccess


func sample_step(axis: Vector2, dash := false) -> void:
	await physics_frame
	step(axis, dash)
	flow.advance(STEP)
	hud._process(0)
	var point: Vector3 = player.position
	var camera: Camera3D = s.room.camera
	steps.store_line(JSON.stringify({"case":label,"step":s.physics_step,"logic":s.logic_seconds,
		"input_xz":[axis.x,axis.y],"dash":dash,"card":str(s.card),"phase":flow.phase,
		"player_sector":[point.x,point.z+s.room.origin_z],"camera_focus_z":s.room._camera_view.x,
		"camera_depth":s.room._camera_view.y,"hud_tenths":hud._tenths,"integrity":s.mission.integrity,
		"aim_sector":[player.aim_point.x,player.aim_point.z+s.room.origin_z],
		"screen_error":camera.unproject_position(player.aim_point).distance_to(Vector2(960,540)),
		"gates":flow.closed_gates}))


func walk_to(axis: Vector2, card: String, phase: String) -> void:
	for i in 160:
		if str(s.card) == card and flow.phase == phase:
			return
		await sample_step(axis)
	check(false,"连续移动到达 "+card+" "+phase,[s.card,flow.phase,player.position])


func open_frame(card: String, at: Vector3, state: World, phase: String, blocking := true) -> void:
	await open_room(card, at, state)
	flow = Flow.new(s,folder.path_join("slot"))
	flow.guard_blocking = blocking
	flow.phase = phase
	flow._refresh_gates()
	s.room.sync_space(s.grid,s.logic_seconds)
	hud.session = s
	await physics_frame


func geometry_guard() -> void:
	label = "R5 几何与试制阻挡"
	var completed := World.new()
	completed.set_terminal("R4","success")
	for blocking in [false,true]:
		await open_frame("LINK-04",Vector3(0,0,-2.25),completed,"passage",blocking)
		await walk_to(Vector2.UP,"R5","prepare")
		for i in 10:
			await sample_step(Vector2.ZERO)
		await physics_frame
		var room = s.room
		check(room.clear_columns==21 and room.clear_rows==17 and room.origin_z==-22,
			"M 房及区域原点", [room.clear_columns,room.clear_rows,room.origin_z])
		var y := 0.5
		ray("实际墙面西",Vector3(0,y,0),Vector3(-12,y,0),Vector3(-10.5,y,0))
		ray("实际墙面东",Vector3(0,y,0),Vector3(12,y,0),Vector3(10.5,y,0))
		ray("实际墙面南",Vector3(4,y,0),Vector3(4,y,12),Vector3(4,y,8.5))
		ray("实际墙面北",Vector3(4,y,0),Vector3(4,y,-12),Vector3(4,y,-8.5))
		ray("战前出口门封闭",Vector3(0,y,0),Vector3(0,y,-12),Vector3(0,y,-8.5))
		var shape = s.infection_view.blocker
		check(is_instance_valid(shape) == blocking,"D05 实体碰撞开关",blocking)
		if blocking:
			ray("B 节点独立阻挡半径 0.60",Vector3(3,y,4),Vector3(-3,y,4),Vector3(0.6,y,4))
		else:
			ray("A 节点可穿越，射线直达西墙",Vector3(3,y,4),Vector3(-12,y,4),Vector3(-10.5,y,4))
		var node: Entity = s.infection_view.functions["R5"]
		check(node.global_position==Vector3(0,0,4) and node.segments.size()==6,
			"处理圆柱中心与六块独立完整度段",[node.global_position,node.segments.size()])
		check(is_inf(s.mission.deadline) and hud._tenths<0 and not s.infection_view._supply.active,
			"准备区没有生效的倒计时或供能区域")
		await walk_to(Vector2.DOWN,"LINK-04","passage")
		check(s.grid.room_terminal("R5")=="active" and s.deployment==null,
			"准备区允许返回，未启动守护或部署")
		await walk_to(Vector2.UP,"R5","battle")
		check(flow.closed_gates.R5_ENTRY and flow.closed_gates.R5 and is_equal_approx(
			s.mission.deadline-s.logic_seconds,30.0),"入战锁双门并开始完整倒计时")
		for i in 28:
			await sample_step(Vector2.ZERO)
		var view: Vector2 = room._camera_view
		check(view==Vector2(-22,17) and absf(room.camera.rotation_degrees.x+68)<0.001
			and absf(room.camera.fov-34.5)<0.001,"固定战斗构图",[view,room.camera.rotation_degrees.x,room.camera.fov])
		check(hud._tenths==ceili((s.mission.deadline-s.logic_seconds)*10) and hud._tenths<300,
			"上方 HUD 读取实际剩余秒数",[hud._tenths,s.mission.deadline,s.logic_seconds])
		check(s.infection_view._supply.active and s.infection_view._supply.receiving,
			"实际站位在供能区内时地面及脚下显示受益",player.position)
		var id := s.combat.spawn_shot("y",Vector3(0,T.SHOT_HEIGHT,2.5),Vector3.BACK,s.logic_seconds,
			5.0,1,-1.0,true,true,"node")
		for i in 15:
			await sample_step(Vector2.ZERO)
		node = s.infection_view.functions["R5"]
		var lit := 0
		for segment in node.segments:
			if segment.material_override != Entity.palette.graphite:
				lit += 1
		check(id>0 and s.mission.integrity==5 and node.integrity==lit and lit==5,
			"真实守护弹扣除一段，五段仍亮",[id,s.mission.integrity,node.integrity,lit])
		# Use the same ordinary controller input on both variants. A crosses
		# the node; B stops one node radius plus one player radius away.
		for i in 37:
			await sample_step(Vector2.UP)
		var direct: Vector3 = player.position
		check((direct.z >= 5.0 if blocking else direct.z<3.0),
			"同一起点普通直走穿过 A、停靠 B",[blocking,direct])
		if blocking:
			for i in 15:
				await sample_step(Vector2.RIGHT)
			for i in 34:
				await sample_step(Vector2.UP)
			check(player.position.z < 3.5,"B 侧移后可绕过节点回防",player.position)


func exit_guard() -> void:
	label = "LINK-05 接续边界"
	var world := World.new()
	world.set_terminal("R4","success")
	world.set_terminal("R5","success")
	world.mark_checkpoint("CP-01","active")
	world.mark_checkpoint("CP-02","active")
	await open_frame("R5",Vector3(0,0,-8.3),world,"clear")
	flow._sealed_entries.R5_ENTRY = true
	flow._refresh_gates()
	await walk_to(Vector2.UP,"LINK-05","passage")
	await walk_to(Vector2.UP,"LINK-05","boundary")
	for i in 75:
		await sample_step(Vector2.UP,i==0)
	var camera = s.room.camera
	check(s.card==&"LINK-05" and s.room.origin_z==-32 and flow.phase=="boundary" and s.deployment==null,
		"连续走到 LINK-05 交付边界",[s.card,flow.phase,player.position])
	ray("未来 R6 边界实际北墙",Vector3(0,0.5,0),Vector3(0,0.5,-9),Vector3(0,0.5,-2.5))
	ray("四格主廊西缘",Vector3(0,0.5,0),Vector3(-5,0.5,0),Vector3(-1.5,0.5,0))
	ray("四格主廊东缘",Vector3(0,0.5,0),Vector3(5,0.5,0),Vector3(1.5,0.5,0))
	check(s.room._camera_view == Vector2(-32,17) and absf(camera.fov-34.5)<0.001,
		"北端镜头稳定",[s.room._camera_view,camera.fov])
	check(flow.can_checkpoint().is_empty() and flow.preview().is_empty() and flow.modal.is_empty()
		and s.grid.function_state("CP-03")=="ready" and not s.grid.access_ready("R6"),
		"无 CP-03 激活、跳过或 R6 开放")
	await walk_to(Vector2.DOWN,"R5","clear")
	check(s.mission.status=="success" and flow.closed_gates.R5_ENTRY and s.deployment==null,
		"从边界步返已成功 R5，未重开守护")


func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	steps = FileAccess.open(folder.path_join("space-steps.jsonl"),FileAccess.WRITE)
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	s = Session.new()
	s.capacity_content_enabled = false
	root.add_child(s)
	hud = Vitals.new()
	root.add_child(hud)
	await geometry_guard()
	await exit_guard()
	hud.free()
	s.free()
	steps.close()
	results.engine = Engine.get_version_info().string
	var file := FileAccess.open(folder.path_join("space.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(results,"",true,true))
	file.close()
	print("P4-E space ",results.checks.size()," checks ",results.failures)
	quit(int(not results.failures.is_empty()))
