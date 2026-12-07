extends "res://tools/p3_b/native_probe.gd"

var paid_shots := 0
var combat_events := []
var recent_pointer := []

func observe_pointer() -> void:
	var transform := root.get_final_transform()
	var camera = main.session.room.camera
	var logical: Vector2 = player.pointer_position
	var entry := [vector2(transform * logical),player.pointer_valid,
		vector2(transform * camera.unproject_position(player.aim_point))]
	if recent_pointer.is_empty() or recent_pointer.back()!=entry:
		recent_pointer.append(entry)
		if recent_pointer.size()>64:
			recent_pointer.pop_front()


func run() -> void:
	exchange = OS.get_cmdline_user_args()[0]
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	main.slot_directory = exchange.path_join("slot")
	root.add_child(app)
	root.add_child(main)
	player = main.session.room.get_node("Cleaner")
	main.session.resources.recorded.connect(func(row):
		if row.accepted and row.kind == "shot": paid_shots += 1)
	main.session.combat.resolved.connect(func(e):
		if e.type in ["shot","target_hit","cancel","exit"]:
			combat_events.append([str(e.type), e.get("id"), e.get("target"), e.get("kind"), e.time,
				vector3(e.get("direction",Vector3.ZERO)),vector3(e.get("position",Vector3.ZERO)),
				vector3(player.aim_direction),vector2(player.pointer_position)]))
	process_frame.connect(observe_pointer)
	root.focus_entered.connect(focus_change.bind(true))
	root.focus_exited.connect(focus_change.bind(false))
	while not main.session.combat.targets.has("T1.N01"):
		await physics_frame
	while true:
		await process_frame
		var request_path := exchange.path_join("command-%d.json" % (last_request+1))
		if not FileAccess.file_exists(request_path):
			continue
		var request: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(request_path))
		last_request = int(request.id)
		var result := sample()
		var room = main.session.room
		var aim: Vector2 = room.camera.unproject_position(main.session.combat.targets["T1.N01"].point)
		result["target_px"] = vector2(root.get_final_transform() * aim)
		result["hp"] = main.session.combat.targets["T1.N01"].hp
		result["paid_shots"] = paid_shots
		result["combat_events"] = combat_events
		result["ground_reprojected_px"] = vector2(root.get_final_transform() * room.camera.unproject_position(player.aim_point))
		result["hwnd"] = DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
		result["recent_pointer"] = recent_pointer.duplicate(true)
		recent_pointer.clear()
		result["id"] = last_request
		var dest := exchange.path_join("%d.json" % last_request)
		var f := FileAccess.open(dest+".part", FileAccess.WRITE)
		f.store_string(JSON.stringify(result))
		f.close()
		DirAccess.rename_absolute(dest+".part",dest)
		if request.op == "finish":
			process_frame.disconnect(observe_pointer)
			main.free()
			quit()
			return
