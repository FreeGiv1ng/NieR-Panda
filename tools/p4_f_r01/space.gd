extends "res://tools/p4_d/camera_space.gd"

const Flow := preload("res://scripts/levels/p4_b_flow.gd")
var flow: Flow
var stream: FileAccess
var samples := 0
var peak_x := 0.0
var peak_residual := 0.0
var outside_player := 0
var first_seen := {}


func open_case(id: String, at: Vector3, grid: World, state: String, hp := 3) -> void:
	await open_room(id,at,grid,hp)
	flow = Flow.new(s,"user://space-unused")
	flow.phase = state
	flow._sealed_entries.R5_ENTRY = true
	flow._refresh_gates()
	await physics_frame


func sample(move := Vector2.ZERO, dash := false, pulse := false) -> void:
	await physics_frame
	var before_x: float = s.room._focus_x
	step(move,dash,pulse)
	flow.advance(STEP)
	var camera: Camera3D = s.room.camera
	var offset: Vector3 = World.Config.origin(str(s.card))
	var residual: float = camera.unproject_position(player.aim_point).distance_to(Vector2(960,540))
	peak_residual = maxf(peak_residual,residual)
	peak_x = maxf(peak_x,absf(s.room._focus_x-before_x)/STEP)
	samples += 1
	if not root.get_visible_rect().has_point(camera.unproject_position(player.position)):
		outside_player += 1
	var births := {}
	if s.card == &"R5-S" and s.deployment != null:
		for id: String in s.deployment.actors:
			var actor = s.deployment.actors[id]
			if first_seen.has(id) or not actor.live():
				continue
			var low := Vector2.INF
			var high := -Vector2.INF
			for mesh: MeshInstance3D in actor.view._meshes:
				for i in 8:
					var at := mesh.to_global(mesh.get_aabb().get_endpoint(i))
					var px := camera.unproject_position(at)
					low=low.min(px)
					high=high.max(px)
			var query:=PhysicsRayQueryParameters3D.create(camera.global_position,
				actor.position+Vector3.UP*.5,1,[player.get_rid()])
			var clear: bool = player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
			births[id]=[low,high,clear]
			first_seen[id]=root.get_visible_rect().has_point(low) and root.get_visible_rect().has_point(high) and clear
	stream.store_line(JSON.stringify({"step":samples,"case":label,"at":s.logic_seconds,"card":s.card,
		"phase":flow.phase,"mission":s.mission.status,"gates":flow.closed_gates,
		"input":[move,dash,pulse],"local":player.position,"position":player.position+offset,
		"velocity":player.velocity,"camera":camera.position+offset,"focus":[s.room._focus_x,s.room._camera_view],
		"aim":player.aim_point+offset,"reprojection_px":residual,"hp":[s.combat.hp,s.combat.max_hp],
		"birth_boxes":births,"file":s.grid.function_state("F"),"capacity":s.grid.function_state("Capacity")},"",true,true))


func move_x(end: float, dash := false) -> void:
	var dir := signf(end - (player.position.x+s.room.origin_x))
	for i in 420:
		if dir*(player.position.x+s.room.origin_x-end)>=0:
			return
		await sample(Vector2.RIGHT*dir,dash and i==0)
	check(false,"移动抵达区域 X="+str(end),player.position)


func established(side_done := false) -> World:
	var world := World.new()
	for id in ["R4","R5"]:
		world.set_terminal(id,"success")
	if side_done:
		world.set_terminal("R5-S","success")
	return world


func geometry_and_entry() -> void:
	label = "REST"
	await open_case("REST",Vector3(-2,0,0),World.new(),"passage")
	check(s.infection_view.functions.has("CP-02") and s.infection_view.functions.has("P-02")
		and not s.infection_view.functions.has("F") and not s.infection_view.functions.has("Capacity"),
		"正式 REST 无旧 F 或晶体实体",s.infection_view.functions.keys())
	await sample(Vector2.ZERO,false,true)
	check(s.grid.function_state("Capacity")=="locked","旧坐标净化不解锁奖励")
	label = "R5 东门守护封锁"
	await open_case("R5",Vector3(9,0,0),World.new(),"battle")
	ray("东门内壁",Vector3(8,.5,0),Vector3(18,.5,0),Vector3(10.5,.5,0))
	for i in 25:
		await sample(Vector2.RIGHT,i==0)
	check(s.card==&"R5" and player.position.x<10.5,"东门挡住实际闪避",player.position)
	label = "通廊、回返与入战"
	await open_case("R5",Vector3(4,0,0),established(),"clear")
	ray("侧廊北内缘",Vector3(13,.5,0),Vector3(13,.5,-5),Vector3(13,.5,-1.5))
	ray("侧廊南内缘",Vector3(13,.5,0),Vector3(13,.5,5),Vector3(13,.5,1.5))
	var room_ref: WeakRef = weakref(s.room)
	var player_ref: WeakRef = weakref(player)
	var ledger = s.resources
	await move_x(17.5)
	check(s.card==&"R5-S" and flow.phase=="prepare" and s.deployment==null,"进入西准备区")
	check(s.room==room_ref.get_ref() and player==player_ref.get_ref() and ledger==s.resources,
		"侧向框架切换保留空间、CLEANER 和能量账本")
	ray("西内缘",Vector3(0,.5,4),Vector3(-15,.5,4),Vector3(-10.5,.5,4))
	ray("东内缘",Vector3(0,.5,4),Vector3(15,.5,4),Vector3(10.5,.5,4))
	ray("北内缘",Vector3(4,.5,0),Vector3(4,.5,-13),Vector3(4,.5,-8.5))
	ray("南内缘",Vector3(4,.5,0),Vector3(4,.5,13),Vector3(4,.5,8.5))
	check(s.room.origin_x==27 and s.room.origin_z==-22 and s.room.clear_columns==21
		and s.room.clear_rows==17,"独立 M 房与区域中心")
	await move_x(14.5)
	check(s.card==&"R5" and flow.phase=="clear","准备区合法原路退出")
	await move_x(19.5,true)
	check(s.card==&"R5-S" and flow.phase=="battle" and s.deployment!=null
		and flow.closed_gates["R5-S_ENTRY"],"再次入场、封锁撤退门并启动实际部署")
	for i in 55:
		await sample()
	ray("战中西门关闭",Vector3(-6,.5,0),Vector3(-14,.5,0),Vector3(-10.5,.5,0))
	var all_inside := true
	for key in s.combat.targets:
		var px: Vector2 = s.room.camera.unproject_position(s.combat.targets[key].point)
		all_inside = all_inside and root.get_visible_rect().has_point(px)
	check(s.combat.targets.size()==5 and all_inside and is_equal_approx(s.room._focus_x,27)
		and s.room._camera_view==Vector2(-22,17),"五名初始敌人中心入屏、固定 M 构图",s.combat.targets.keys())
	check(absf(s.room.camera.rotation_degrees.x+68)<.001 and absf(s.room.camera.fov-34.5)<.001,
		"68° 俯角、34.5° FOV")
	check(s.grid.function_state("Capacity")=="locked","首波期间奖励锁定")
	check(first_seen.size()==5 and not first_seen.values().has(false),"首波全部实体出生帧包围盒入屏且无遮挡",first_seen)
	label = "支线未完成"
	await open_case("R5-S",Vector3(-2,0,0),established(),"prepare")
	await sample(Vector2.ZERO,false,true)
	check(s.grid.function_state("F")=="infected" and s.grid.function_state("Capacity")=="locked",
		"支线未完成时在 F 脚下实际支付净化仍锁定")


func optional_reward() -> void:
	label = "支线成功后的独立奖励"
	await open_case("R5-S",Vector3(-2,0,0),established(true),"clear")
	var actors := s.infection_view.functions
	check(actors.has("F") and actors.F.position==Vector3(-2,0,0) and actors.has("Capacity")
		and actors.Capacity.position==Vector3(3,0,0),"文件和晶体实体位于不同坐标")
	await sample(Vector2.ZERO,false,true)
	check(s.grid.function_state("F")=="cleansed" and s.grid.function_state("Capacity")=="ready"
		and s.combat.hp==3 and s.combat.max_hp==5,"净化时保持 3/5")
	await move_x(14.5)
	check(s.card==&"R5" and s.grid.function_state("Capacity")=="ready","可放弃未领取晶体原路返回")
	await move_x(30)
	check(s.card==&"R5-S" and flow.phase=="clear" and s.deployment==null and
		s.grid.function_state("Capacity")=="spent" and s.combat.hp==4 and s.combat.max_hp==6,
		"重返已清支线，近距领取一次增加到 4/6")
	await move_x(14.5)
	await move_x(30)
	check(s.combat.hp==4 and s.combat.max_hp==6 and s.grid.function_state("Capacity")=="spent",
		"反复进出和靠近不再增容")
	await move_x(5)
	for i in 18:
		await sample()
	check(s.card==&"R5" and flow.phase=="clear" and s.room._focus_x==0.0,
		"回程恢复 R5 固定构图")
	check(peak_x<=27.001 and peak_x>0 and peak_residual<.001,"逐步侧向限速与真实指针投影",
		{"peak_x":peak_x,"max_reprojection_px":peak_residual,"samples":samples})
	check(outside_player==0,"移动、闪避、回返、战斗入场及奖励期间玩家中心逐步入屏",outside_player)


func run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	root.size=Vector2i(1920,1080)
	root.content_scale_size=root.size
	s=Session.new()
	s.side_capacity=true
	root.add_child(s)
	stream=FileAccess.open(folder.path_join("side.jsonl"),FileAccess.WRITE)
	await geometry_and_entry()
	await optional_reward()
	stream.close()
	s.free()
	results.engine=Engine.get_version_info().string
	var out:=FileAccess.open(folder.path_join("space.json"),FileAccess.WRITE)
	out.store_line(JSON.stringify(results,"",true,true))
	print("R01 branch space ",results.checks.size()," checks ",samples," steps ",results.failures)
	quit(int(not results.failures.is_empty()))
