extends SceneTree

const LAB := preload("res://tools/p3_e/lab.tscn")
const MAIN := preload("res://main.tscn")
const RoomSpec := preload("res://scripts/world/room_spec.gd")
var out: String
var errors: Array[String] = []
var lab: Node
var main: Node
var sampling := false
var serial := 0
var tick := 0
var sign_x := 1
var ticks: Array = []
var events: Array = []
var prior_cells := -1

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	lab._unhandled_key_input(e)

func picture(label: String) -> void:
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(label + ".png")) == OK, "capture " + label)

func lab_trial() -> void:
	lab = LAB.instantiate()
	root.add_child(lab)
	for i in 6:
		key(KEY_1 + i)
		for j in 4:
			await physics_frame
		check(lab.mode == i and lab.session.active(), "lab " + str(i+1))
		await picture("lab-%d" % (i+1))
		if i < 3:
			var shooter: Node = lab.session.room.get_node("Cleaner")
			var pixel: Vector2 = lab.session.room.camera.unproject_position(lab.target_model.position)
			shooter.set_replay_enabled(true)
			shooter.set_replay_input(Vector2.ZERO,pixel,true,true)
			for j in 100:
				await physics_frame
			check(not lab.target_model.visible and lab.session.combat.targets["lab_target"].hp == 0, "shootable lab target " + str(i+1))
			check((lab.session.mission.status == "success") == (i == 1), "mandatory objectives " + str(i+1))
		if i == 3:
			for option in ["A", "B"]:
				if option == "B":
					key(KEY_Q)
				key(KEY_F)
				for j in 5:
					await physics_frame
				var left: int = lab.session.grid.remaining("R3.A").size()
				events.append({"window_pair":option,"remaining_A":left,"energy":lab.session.resources.energy})
				check(left == (0 if option == "A" else 21) and lab.session.resources.energy < 80, "D04 " + option)
		if i == 5:
			for block in [false,true]:
				if block:
					key(KEY_Q)
				var p: Node = lab.session.room.get_node("Cleaner")
				p.set_replay_enabled(true)
				p.set_replay_input(Vector2.RIGHT, Vector2(1180, 400))
				for j in 28:
					await physics_frame
				events.append({"blocking":block,"at_28":p.position})
				check((p.position.x < -0.5) == block, "D05 travel")
				await picture("guard-" + ("blocking" if block else "passable"))
			key(KEY_V)
			var p: Node = lab.session.room.get_node("Cleaner")
			p.set_replay_enabled(true)
			p.set_replay_input(Vector2.ZERO,Vector2(1100,400),true,false,false,true)
			for j in 5:
				await physics_frame
			key(KEY_G)
			check(not lab.session.grid.infected("LINK-02.H-01"), "early H remains clean on re-entry")
	lab.free()
	lab = null

func feed() -> void:
	if not is_instance_valid(main):
		return
	var s = main.session
	var player = s.room.get_node("Cleaner")
	var pos: Vector3 = player.position
	if pos.x > -5.9:
		sign_x = -1
	elif pos.x < -8.0:
		sign_x = 1
	player.set_replay_input(Vector2(sign_x,0),Vector2(1210,400),true,tick%180<37,false,tick%180==30)
	while s.combat.shots.size() < 36:
		var side := 1.0 if serial%2 == 0 else -1.0
		s.combat.spawn_shot("n" if serial%3 == 0 else "y",Vector3(side*9,0.58,1+(serial%7)*0.74),
				Vector3.LEFT*side,s.logic_seconds,5.0)
		serial += 1
	var cells: int = s.grid.remaining("R3.A").size()
	if sampling:
		ticks.append([tick,s.logic_seconds,pos.x,pos.z,s.combat.hp,s.resources.energy,s.combat.shots.size(),
				cells,s.grid.progress("R3"),s.combat.last_step_usec,s.last_view_usec])
		if cells != prior_cells:
			events.append({"tick":tick,"time":s.logic_seconds,"A":cells,"C":s.grid.remaining("R3.C").size()})
	prior_cells = cells
	tick += 1

func measure() -> Dictionary:
	main = MAIN.instantiate()
	var spec := RoomSpec.new()
	spec.card = "R3"
	main.initial_room = spec
	root.add_child(main)
	main.session.room.get_node("Cleaner").position = Vector3(-7,0,-5)
	main.session.room.get_node("Cleaner").set_replay_enabled(true)
	main.session.mission.spread_period = 2.0
	main.session.mission.next_spread = 2.0
	physics_frame.connect(feed)
	while tick < 75:
		await physics_frame
	var stamps := PackedInt64Array([Time.get_ticks_usec()])
	sampling = true
	while stamps[-1] - stamps[0] < 8_000_000:
		await RenderingServer.frame_post_draw
		stamps.append(Time.get_ticks_usec())
	sampling = false
	physics_frame.disconnect(feed)
	var f := FileAccess.open(out.path_join("frames.csv"), FileAccess.WRITE)
	f.store_line("frame,end_us,interval_us")
	for i in range(1, stamps.size()):
		f.store_line("%d,%d,%d" % [i,stamps[i],stamps[i]-stamps[i-1]])
	f.close()
	f = FileAccess.open(out.path_join("ticks.csv"),FileAccess.WRITE)
	f.store_line("tick,time,x,z,hp,energy,live,A,progress,combat_us,view_sync_us")
	for row: Array in ticks:
		f.store_csv_line(PackedStringArray(row))
	f.close()
	await picture("load-R3")
	var cfg := {"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
			"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"msaa":root.msaa_3d,
			"client":[root.size.x,root.size.y],"texture":[root.get_texture().get_width(),root.get_texture().get_height()],
			"frames":stamps.size()-1,"ticks":ticks.size(),"spread_period":2.0,"target_live":36}
	check(cfg.driver == "vulkan" and cfg.renderer == "forward_plus" and cfg.msaa == Viewport.MSAA_4X and cfg.client == [1920,1080] and cfg.texture == cfg.client,"D02 window")
	check(ticks.size() >= 400 and ticks.any(func(row): return row[7] == 0) and ticks.any(func(row): return row[7] == 21), "sampled active and cleansed terrain")
	main.free()
	main = null
	return cfg

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	await lab_trial()
	var config := await measure()
	var f := FileAccess.open(out.path_join("probe.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"config":config,"events":events,"failures":errors},"  ",true,true))
	f.close()
	quit(1 if errors else 0)
