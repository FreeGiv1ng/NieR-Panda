extends "res://tools/p4_b/space_check.gd"


func deploy() -> void:
	var card := str(s.card)
	check(s.deploy_enemies(Cards.roster(card),Cards.protections(card),Cards.sources(card),Cards.budget(card)),
		"正式阵容、保护与复制配置生效")


func ray(label_: String, from: Vector3, to: Vector3, expected: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(from,to,1,[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	check(not hit.is_empty() and hit.position.distance_to(expected)<0.0001,label_,hit.get("position"))


func actual_space() -> void:
	label = "DATA · REST"
	await open_room("REST", Vector3(0,0,4))
	var funcs := s.infection_view.functions
	check(funcs.has("CP-02") and funcs["CP-02"].position == Vector3(0,0,-2),"CP-02 功能中心")
	check(funcs.has("P-02") and funcs["P-02"].position == Vector3(0,0,-4),"P-02 功能中心")
	check(not funcs.has("F") and not funcs.has("Capacity"),"正式休整区只呈现已开放功能",funcs.keys())
	s.room.set_gates({"R3":false})
	await physics_frame
	var y := 0.5
	ray("15 格净宽西缘",Vector3(0,y,0),Vector3(-15,y,0),Vector3(-7.5,y,0))
	ray("15 格净宽东缘",Vector3(0,y,0),Vector3(15,y,0),Vector3(7.5,y,0))
	ray("13 格净深北缘",Vector3(4,y,0),Vector3(4,y,-15),Vector3(4,y,-6.5))
	ray("13 格净深南缘",Vector3(4,y,0),Vector3(4,y,15),Vector3(4,y,6.5))
	ray("R3 北侧 −56.5",Vector3(4,y,16),Vector3(4,y,8),Vector3(4,y,10.5))
	ray("4 格连接净宽西缘",Vector3(0,y,8),Vector3(-5,y,8),Vector3(-1.5,y,8))
	ray("4 格连接净宽东缘",Vector3(0,y,8),Vector3(5,y,8),Vector3(1.5,y,8))
	label = "PROCESS · R4"
	await open_room("R4", Vector3(-1,0,6))
	s.room.set_gates({"R4":true})
	await physics_frame
	ray("南侧封闭单向抵达",Vector3(0,y,0),Vector3(0,y,12),Vector3(0,y,8.5))
	ray("21 格净宽西缘",Vector3(0,y,0),Vector3(-16,y,0),Vector3(-10.5,y,0))
	ray("21 格净宽东缘",Vector3(0,y,0),Vector3(16,y,0),Vector3(10.5,y,0))
	ray("17 格净深北缘",Vector3(4,y,0),Vector3(4,y,-16),Vector3(4,y,-8.5))
	ray("北门物理封闭",Vector3(0,y,0),Vector3(0,y,-16),Vector3(0,y,-8.5))
	ray("23 格包络西缘",Vector3(-20,y,0),Vector3(0,y,0),Vector3(-11.5,y,0))
	ray("23 格包络东缘",Vector3(20,y,0),Vector3(0,y,0),Vector3(11.5,y,0))
	ray("19 格包络北缘",Vector3(5,y,-20),Vector3(5,y,0),Vector3(5,y,-9.5))
	ray("19 格包络南缘",Vector3(5,y,20),Vector3(5,y,0),Vector3(5,y,9.5))
	s.room.set_gates({"R4":false})
	await physics_frame
	ray("5 格连接及真实阶段末墙",Vector3(0,y,-7),Vector3(0,y,-18),Vector3(0,y,-13.5))
	ray("走廊东壁",Vector3(0,y,-13),Vector3(8,y,-13),Vector3(1.5,y,-13))
	ray("走廊西壁",Vector3(0,y,-13),Vector3(-8,y,-13),Vector3(-1.5,y,-13))
	ray("左舱净宽及无阻装置",Vector3(0,y,-11),Vector3(-8,y,-11),Vector3(-4.5,y,-11))
	ray("左舱净深北缘",Vector3(-3,y,-11),Vector3(-3,y,-16),Vector3(-3,y,-12.5))
	ray("左舱净深南缘",Vector3(-3,y,-11),Vector3(-3,y,-7),Vector3(-3,y,-9.5))
	var hub = s.room._views["LINK-04"].functions["H-03"]
	check(hub.global_position == Vector3(-3,0,-11),"H-03 实体功能中心",hub.global_position)


func run() -> void:
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	s = Session.new()
	s.capacity_content_enabled = false
	root.add_child(s)
	await actual_space()
	await reward("H-03","R4","LINK-04")
	var spent := s.grid
	await open_room("LINK-04",Vector3(-3,0,0),spent,3)
	step(Vector2.ZERO,false,true)
	step()
	check(s.grid.function_state("H-03")=="spent" and s.combat.hp==3,
		"回到已领取侧舱并再次实际净化，奖励仍已消费",[s.grid.function_state("H-03"),s.combat.hp])
	s.free()
	results.engine = Engine.get_version_info().string
	var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_line(JSON.stringify(results,"",true,true))
	print("P4-D geometry and pickup ",results.checks.size()," checks ",results.failures)
	quit(int(not results.failures.is_empty()))
