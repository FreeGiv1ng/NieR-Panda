extends "res://tools/p4_d/camera_space.gd"

const Flow := preload("res://scripts/levels/p4_b_flow.gd")
var flow: Flow


func space_and_capacity() -> void:
	label = "REST · F 及独立容量"
	await open_room("REST",Vector3(-2,0,0),World.new(),3)
	var view := s.infection_view
	var actors := view.functions
	for id in ["F","Capacity","CP-02","P-02"]:
		check(actors.has(id),id+" 实体已加载",actors.keys())
	for pair in [["F",Vector3(-2,0,0)],["Capacity",Vector3(3,0,0)],
			["CP-02",Vector3(0,0,-2)],["P-02",Vector3(0,0,-4)]]:
		check(actors[pair[0]].position == pair[1],pair[0]+" 真实实体中心",actors[pair[0]].position)
	var file_mesh: WeakRef = weakref(actors.F)
	var node_mesh: WeakRef = weakref(actors.Capacity)
	step(Vector2.ZERO,false,true)
	check(s.grid.function_state("F")=="cleansed" and s.grid.function_state("Capacity")=="ready"
		and s.combat.hp==3 and s.combat.max_hp==5,"付费脉冲净化文件，离开容量节点五格")
	for i in 60:
		await physics_frame
		step(Vector2.RIGHT)
		if s.grid.function_state("Capacity")=="spent":
			break
	check(s.grid.function_state("Capacity")=="spent" and s.combat.hp==4
		and s.combat.max_hp==6 and player.position.distance_to(actors.Capacity.position)<=1.1,
		"靠近独立节点，3/5 → 4/6",[player.position,s.combat.hp,s.combat.max_hp])
	step()
	check(s.combat.hp==4 and s.combat.max_hp==6,"停留无需输入，不重复领取")
	var grid := s.grid
	await open_room("R6",Vector3(0,0,8),grid,3)
	check(file_mesh.get_ref()==null and node_mesh.get_ref()==null,
		"区域替换释放旧 F 文件及容量实体")
	label = "R6 · 25×21 净空间与惯性区"
	var y := 0.5
	ray("西内缘",Vector3(0,y,0),Vector3(-16,y,0),Vector3(-12.5,y,0))
	ray("东内缘",Vector3(0,y,0),Vector3(16,y,0),Vector3(12.5,y,0))
	ray("北内缘",Vector3(4,y,0),Vector3(4,y,-16),Vector3(4,y,-10.5))
	ray("南内缘",Vector3(4,y,0),Vector3(4,y,16),Vector3(4,y,10.5))
	ray("西外缘",Vector3(-16,y,0),Vector3(0,y,0),Vector3(-13.5,y,0))
	ray("北外缘",Vector3(4,y,-16),Vector3(4,y,0),Vector3(4,y,-11.5))
	ray("LINK-05 净宽西缘",Vector3(0,y,13),Vector3(-5,y,13),Vector3(-1.5,y,13))
	ray("LINK-05 净宽东缘",Vector3(0,y,13),Vector3(5,y,13),Vector3(1.5,y,13))
	check(s.room.origin_z==-45 and s.room.clear_columns==25 and s.room.clear_rows==21
		and s.grid.remaining("R6.A").size()==21 and s.grid.zones["R6.A"].center==Vector2i(-4,3),
		"房中心、型号与 I-21 实体")
	check(s.room._portal.position==Vector3(0,0,-53) and s.room._portal.global_position==Vector3(0,0,-8)
		and s.room._portal.state=="locked","P-03 北侧局部 (0,−8) 仅在清场后开放",s.room._portal.global_position)
	var cp = s.room._views["LINK-05"].functions["CP-03"]
	check(cp.global_position==Vector3(0,0,13),"CP-03 实体区域坐标 −32",cp.global_position)


func handoff() -> void:
	label = "P-03 · 活资源、事务与区域释放"
	var grid := World.new()
	grid.set_terminal("R6","success")
	await open_room("R6",Space.P03_POINT,grid,3)
	s.room_factory = Space.create
	flow = Flow.new(s,"user://p4-f-space-unused")
	flow.phase = "clear"
	var cleaner_ref: WeakRef = weakref(player)
	var room_ref: WeakRef = weakref(s.room)
	var combat_ref: WeakRef = weakref(s.combat)
	var portal_ref: WeakRef = weakref(s.room._portal)
	var account := s.resources
	var before_generation := s.generation
	s.combat.set_life(4,6)
	player.set_replay_input(Vector2.ZERO,Vector2(1170,490),true,true,false,true)
	s._physics_process(STEP)
	var before := [s.combat.hp,s.combat.max_hp,account.energy,account.pulse_ready-s.logic_seconds,
		account.fast_after-s.logic_seconds,s._next_shot-s.logic_seconds]
	check(before[2]<100 and before[3]>2.4 and before[5]>0,"真实同刻付费净化与射击留有冷却",before)
	check(flow.interact() and flow.phase=="extract" and s.suspended,"P-03 接近按 E 后实际抽离")
	for i in 54:
		flow.advance(STEP)
		s.set_physics_process(false)
	var after := [s.combat.hp,s.combat.max_hp,s.resources.energy,s.resources.pulse_ready,
		s.resources.fast_after,s._next_shot]
	check(before==after,"生命、容量、能量、脉冲冷却、快回能等待、射击间隔按剩余时间移交",[before,after])
	check(s.generation==before_generation+1 and s.card==&"ACCESS" and flow.phase=="boundary"
		and not s.suspended and s.room.get_node("Cleaner").position==Vector3(0,0,3),
		"新区域重组完成后在 (0,3) 恢复控制",[s.generation,s.card,flow.phase])
	check(room_ref.get_ref()==null and combat_ref.get_ref()==null and cleaner_ref.get_ref()==null
		and portal_ref.get_ref()==null and not account.active,"旧房、战斗、玩家、传输台释放，旧账关闭")
	check(s.grid==grid and s.deployment==null and not flow.victory_locked
		and s.room.clear_columns==13 and s.room.clear_rows==11,"安全区继承世界，未生成敌人或胜利事件")
	check(not flow.transition("R6") and flow.can_checkpoint().is_empty() and flow.preview().is_empty()
		and not flow.interact() and not s.infection_view.visible,"单向边界、CP-BOSS 未接入")
	player=s.room.get_node("Cleaner")
	await physics_frame
	ray("安全区南缘",Vector3(2,.5,0),Vector3(2,.5,8),Vector3(2,.5,5.5))
	ray("安全区北缘",Vector3(0,.5,0),Vector3(0,.5,-8),Vector3(0,.5,-5.5))
	ray("安全区东缘",Vector3(0,.5,0),Vector3(8,.5,0),Vector3(6.5,.5,0))


func run() -> void:
	root.size=Vector2i(1920,1080)
	root.content_scale_size=root.size
	s=Session.new()
	root.add_child(s)
	await space_and_capacity()
	await handoff()
	s.free()
	results.engine=Engine.get_version_info().string
	var out:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	out.store_line(JSON.stringify(results,"",true,true))
	print("P4-F space ",results.checks.size()," checks ",results.failures)
	quit(int(not results.failures.is_empty()))
