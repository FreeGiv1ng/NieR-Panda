extends "res://tools/p3_e/guard_camera.gd"

const Session := preload("res://scripts/core/game_session.gd")
const Area := preload("res://scripts/levels/p4_b_space.gd")
const Flow := preload("res://scripts/levels/p4_b_flow.gd")
const Campaign := preload("res://scenes/game/campaign.tscn")
var folder := ""
var results := []


func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.msaa_3d = Viewport.MSAA_4X
	for blocking in [false,true]:
		var campaign = Campaign.instantiate()
		campaign.slot_directory = folder.path_join("slot")
		root.add_child(campaign)
		var session: Session = campaign.session
		var flow: Flow = campaign.flow
		# This visual fixture starts at the same far-side position as the P3-E
		# comparison; deployment, supply, collision and the HUD use the live room.
		var spec := Spec.new()
		spec.card = &"R5"
		var world := World.new()
		world.set_terminal("R4","success")
		var ok := session.replace_room(spec,317,world,5,5,100.0,Vector3(0,0,2),Area.create(spec))
		assert(ok)
		flow.phase = "prepare"
		flow.guard_blocking = blocking
		flow.guard_expanded = true
		flow.guard_node_first = false
		session.infection_view.set_guard_blocking(blocking)
		flow.advance(0)
		session.set_physics_process(false)
		campaign.set_physics_process(false)
		var player = session.room.get_node("Cleaner")
		player.set_replay_enabled(true)
		await physics_frame
		for i in 61:
			player.set_replay_input(Vector2.ZERO,Vector2(960,540),true)
			session._physics_process(1.0/60.0)
			flow.advance(1.0/60.0)
		for i in 31:
			player.set_replay_input(Vector2.DOWN,Vector2(960,540),true)
			session._physics_process(1.0/60.0)
			flow.advance(1.0/60.0)
			if i in [13,19,30]:
				await photograph(session, blocking, i+1)
		campaign.free()
	var summary := {"engine":Engine.get_version_info().string,"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"msaa":root.msaa_3d,"window":root.size,
		"physics_hz":Engine.physics_ticks_per_second,"failures":failures,"samples":results}
	var file := FileAccess.open(folder.path_join("visibility.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(summary,"",true,true))
	file.close()
	print("R5 candidate visible pixels ",results)
	quit(int(failures>0))


func photograph(s: Session, blocking: bool, step: int) -> void:
	var candidate := "B" if blocking else "A"
	var player = s.room.get_node("Cleaner")
	var model = player.get_node("Model")
	var guardian: Node3D = s.infection_view.functions["R5"]
	var center: Vector2 = s.room.camera.unproject_position(player.position+Vector3.UP*0.6)
	var rect := Rect2i(Vector2i(center)-Vector2i(65,65),Vector2i(130,130))
	var both := await _take_frame()
	if step==20:
		failures += int(both.save_png(folder.path_join("guard-"+candidate+".png")) != OK)
	model.hide()
	var node_only := await _take_frame()
	guardian.hide()
	var neither := await _take_frame()
	model.show()
	var player_only := await _take_frame()
	guardian.show()
	var total := 0
	var visible_pixels := 0
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if _different(neither.get_pixel(x,y),player_only.get_pixel(x,y)):
				total += 1
				if _different(node_only.get_pixel(x,y),both.get_pixel(x,y)):
					visible_pixels += 1
	failures += int(total==0 or s.mission.status!="active" or s.deployment.actors.is_empty())
	results.append({"d05":candidate,"step":step,"point":player.position,"center":center,"crop":rect,
		"visible":visible_pixels,"total":total,"actors":s.deployment.actors.keys(),"logic":s.logic_seconds,
		"integrity":s.mission.integrity,"hp":s.combat.hp,"supply":s.mission.supply_active})
