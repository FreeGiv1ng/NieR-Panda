extends "res://tools/p4_d/camera_space.gd"

# Controlled starting positions and an activated access gate isolate the geometry.
# Attacks and input below use the formal room, combat clock and real player body.
const CENTER := Vector3(0,0,-2)
const Flow := preload("res://scripts/levels/p4_b_flow.gd")
var folder: String
var native := false
var trace: FileAccess
var frames := []
var clearance := INF
var touching := 0


func install(radius: float, spawn: Vector3) -> void:
	var grid := World.new()
	grid.mark_checkpoint("CP-BOSS","active")
	await open_room("B",spawn,grid)
	s.room.core_radius = radius
	s.room.set_gates({"ACCESS_EXIT":false,"B_ENTRY":true})
	s.room.sync_boss(s)
	s.combat.set_room_walls(s.room)
	clearance = INF
	touching = 0
	await physics_frame


func motion(axes: Vector2, dash := false, pulse := false, fire := false) -> void:
	await physics_frame
	var camera: Camera3D = s.room.camera
	var pointer := camera.unproject_position(CENTER)
	player.set_replay_input(axes,pointer,true,fire,dash,pulse)
	s._physics_process(STEP)
	s.room.sync_boss(s)
	for col: KinematicCollision3D in player.contacts:
		touching += int(col.get_collider() == s.room.get_node("CoreBody"))
	for leg: Dictionary in player.motion_path:
		var a: Vector3 = leg.from
		var d: Vector3 = leg.to-a
		var nearest := a if d.length_squared() == 0 else a+d*clampf((CENTER-a).dot(d)/d.length_squared(),0,1)
		clearance = minf(clearance,nearest.distance_to(CENTER))
	trace.store_line(JSON.stringify({"case":label,"time":s.logic_seconds,"input":[axes,dash,pulse,fire],"player":player.position,
		"path":player.motion_path,"aim":player.aim_point,"camera":camera.transform,"min_gap":clearance,"hp":s.combat.hp,
		"energy":s.resources.energy,"shots":s.combat.shots.size(),"touch":touching},"",true,true))


func travel(goal: Vector2) -> void:
	for i in 420:
		var d := goal-Vector2(player.position.x,player.position.z)
		if d.length() < 0.15:
			return
		await motion(d.normalized())
	check(false,"连续路线抵达 "+str(goal),player.position)


func measure_pixels(radius: float) -> void:
	var p: Vector3 = player.position
	var nearest := INF
	var chosen := 0
	for id: int in s.combat.shots:
		var shot: Dictionary = s.combat.shots[id]
		if shot.kind == "n" and shot.pos.distance_to(p) < nearest:
			chosen = id
			nearest = shot.pos.distance_to(p)
	check(chosen > 0,"B02 正式混合环存在实际 N 弹",chosen)
	if chosen == 0:
		return
	var orb: Node3D = s.combat.shots[chosen].view
	var panda: Node3D = s.room.get_node("CoreBody/PandaCore")
	var cleaner: Node3D = player.get_node("Model")
	var cam: Camera3D = s.room.camera
	var key := "%d-rear-ring" % roundi(radius*100)
	var crop := Rect2i(Vector2i(cam.unproject_position(p+Vector3.UP*0.5)),Vector2i.ONE)
	crop = crop.expand(Vector2i(cam.unproject_position(orb.position))).grow(75)
	frames.append({"key":key,"player":p,"shot":chosen,"N_position":orb.position,"time":s.logic_seconds,
		"crop":crop,"camera":cam.transform,"shot_count":s.combat.shots.size()})
	if native:
		for mask in [7,6,2,3,5,1]:
			cleaner.visible = bool(mask&1)
			orb.visible = bool(mask&2)
			panda.visible = bool(mask&4)
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			check(img.get_region(crop).save_png(folder.path_join("%s-%d.png"%[key,mask])) == OK,"保存原生像素 "+str(mask))
			if mask == 7:
				check(img.save_png(folder.path_join(key+"-scene.png")) == OK,"保存 1080p 完整实景")
		cleaner.show()
		orb.show()
		panda.show()


func activation(repeat: bool, dash: bool) -> void:
	label = "实门与安全激活 repeat=%s dash=%s" % [repeat,dash]
	var grid := World.new()
	grid.mark_checkpoint("CP-BOSS","active")
	await open_room("ACCESS",Vector3(0,0,1.5),grid)
	var flow := Flow.new(s,"user://geometry-unused")
	flow.phase = "boundary"
	flow._boss_repeat = repeat
	flow._refresh_gates()
	var locked := 0
	var attacks_before := 0
	var seam_error := INF
	for i in 420:
		if flow.phase == "battle": break
		await physics_frame
		if not s.suspended:
			player.set_replay_input(Vector2.UP,Vector2(960,540),true,false,dash and i%12 == 0,false)
			s._physics_process(STEP)
		else:
			locked += 1
		attacks_before += s.combat.shots.size()
		var prior: StringName = s.card
		flow.advance(STEP)
		s.room.sync_boss(s)
		if prior == &"ACCESS" and s.card == &"B":
			seam_error = player.position.distance_to(player.motion_path.back().to)
		trace.store_line(JSON.stringify({"case":label,"at":s.logic_seconds,"phase":flow.phase,"local":player.position,
			"camera":s.room._camera_view,"locked_steps":locked,"gates":flow.closed_gates},"",true,true))
	check(flow.phase == "battle" and s.room.boss_camera_settled() and not s.suspended and s.boss.phase == 1,
		"镜头稳定、控制恢复后启用正式时钟",flow.phase)
	check(attacks_before == 0 and s.combat.hp == 5,"过渡无有效攻击")
	check(seam_error < 0.00001,"跨框位置与实际物理步的路径终点一致",seam_error)
	check(locked<=60 if repeat else (locked>=120 and locked<=240),"首次 2–4 秒或重试 ≤1 秒",locked)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	native = args.has("render")
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	root.msaa_3d = Viewport.MSAA_4X
	trace = FileAccess.open(folder.path_join("trace.jsonl"),FileAccess.WRITE)
	s = Session.new()
	root.add_child(s)
	for repeat: bool in [false,true]:
		for dash: bool in [false,true]:
			await activation(repeat,dash)
	for r: float in [1.20,1.50]:
		label = "阻挡、绕行及四角 "+str(r)
		await install(r,Vector3(0,0,5))
		check(s.room.clear_columns == 29 and s.room.clear_rows == 25 and s.room.boss_camera_settled(),"XL 固定构图")
		ray("西墙",Vector3(0,.5,3),Vector3(-18,.5,3),Vector3(-14.5,.5,3))
		ray("东墙",Vector3(0,.5,3),Vector3(18,.5,3),Vector3(14.5,.5,3))
		ray("封闭战斗入口",Vector3(0,.5,6),Vector3(0,.5,16),Vector3(0,.5,12.5))
		for i in 65:
			await motion(Vector2.UP,i==37)
		check(touching>0 and absf(player.position.distance_to(CENTER)-(r+player.movement_radius))<0.07,"移动与闪避撞到实际实体",player.position)
		await travel(Vector2(3,1))
		await travel(Vector2(3,-4.5))
		await travel(Vector2(0,-5))
		for i in 14: await motion(Vector2.ZERO)
		for i in 26:
			var toward := CENTER-Vector3(player.position)
			await motion(Vector2(toward.x,toward.z).normalized(),i==4)
		check(clearance>=r+player.movement_radius-0.015 and player.position.z<CENTER.z-r,"切向绕行、背后闪避及所有物理线段净距",clearance)
		for corner: Vector2 in [Vector2(-13.3,-11.5),Vector2(13.3,-11.5),Vector2(13.3,11.5),Vector2(-13.3,11.5)]:
			await travel(corner)
			check(root.get_visible_rect().has_point(s.room.camera.unproject_position(player.position)),"四角可达且在画面内",player.position)
		label = "前后贴体与真实攻击 "+str(r)
		await install(r,Vector3(0,0,-5.0))
		for i in 30: await motion(Vector2.DOWN)
		check(s.start_boss(),"正式攻击时钟启动")
		var start: float = s.logic_seconds
		while s.logic_seconds < start+4.23:
			await motion(Vector2.DOWN)
		check(s.combat.hp<5 and s.combat.hp>0,"贴近正后方承受真实攻击，非永久安全点",s.combat.hp)
		await measure_pixels(r)
		var before: int = s.combat.targets["PANDA CORE"].hp
		for i in 25: await motion(Vector2.ZERO,false,i==0,i>2)
		check(s.combat.targets["PANDA CORE"].hp<before and s.grid.infected("B.ROOT"),"后方屏幕投影实际命中，脉冲保留根感染",s.combat.targets["PANDA CORE"].hp)
	s.free()
	trace.close()
	results.frames = frames
	var file := FileAccess.open(folder.path_join("results.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(results,"  ",true,true))
	print("CORE geometry ",results.checks.size()," checks, ",results.failures)
	quit(int(not results.failures.is_empty()))
