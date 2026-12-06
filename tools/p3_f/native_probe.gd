extends "res://tools/p3_b/native_probe.gd"

var counts := {"shot":0,"dash":0,"pulse":0}

func _watch(kind: StringName, _id: int, _gen: int, _seq: int, _step: int, _time: float) -> void:
	if kind == &"session_ready":
		_bind_account()

func _bind_account() -> void:
	counts = {"shot":0,"dash":0,"pulse":0}
	main.session.resources.recorded.connect(func(entry: Dictionary):
		if counts.has(entry.kind) and entry.accepted:
			counts[entry.kind] += 1)

func sample() -> Dictionary:
	player = main.session.room.get_node("Cleaner")
	var row := super()
	var s = main.session
	var buttons := []
	for button: Button in main.ui._buttons.get_children():
		var center := button.get_global_rect().get_center()
		var px := root.get_final_transform() * center
		buttons.append({"label":button.text,"client_center":[px.x,px.y]})
	row.merge({"page":main.ui.page,"modal":main.flow.modal,"hint":main.flow.can_checkpoint(),"clock":s.logic_seconds,
		"room":s.card,"hp":s.combat.hp,"max_hp":s.combat.max_hp,"energy":s.resources.energy,
		"actions":counts,"buttons":buttons,"feedback":main.ui._feedback.text,
		"restore":main.ui.last_restore.duplicate(true),"latest":main.flow.slot_info().state})
	return row

func entry_scene() -> String:
	return "res://tools/p3_f/lab.tscn"

func bind_session() -> void:
	_bind_account()
	main.session.lifecycle.connect(_watch)

func run() -> void:
	exchange = OS.get_cmdline_user_args()[0]
	main = load(entry_scene()).instantiate()
	main.lab_root = OS.get_cmdline_user_args()[1]
	root.add_child(app)
	root.add_child(main)
	bind_session()
	root.focus_entered.connect(focus_change.bind(true))
	root.focus_exited.connect(focus_change.bind(false))
	while true:
		await process_frame
		var path := exchange.path_join("command-%d.json" % (last_request+1))
		if not FileAccess.file_exists(path):
			continue
		var cmd_file := FileAccess.open(path, FileAccess.READ)
		if cmd_file == null:
			continue
		var parser := JSON.new()
		if parser.parse(cmd_file.get_as_text()) != OK:
			continue
		var req = parser.data
		if not req is Dictionary:
			continue
		last_request += 1
		if req.op == "fullscreen":
			root.mode = Window.MODE_FULLSCREEN if req.on else Window.MODE_WINDOWED
			for i in 6:
				await RenderingServer.frame_post_draw
		var row := sample()
		if req.op == "fullscreen":
			row["window_mode"] = root.mode
		if req.op == "config":
			row.merge({"hwnd":DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE),
				"engine":Engine.get_version_info().string,"msaa":root.msaa_3d,"gpu":RenderingServer.get_video_adapter_name(),
				"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name()})
		if req.op == "shot":
			await RenderingServer.frame_post_draw
			row["png_error"] = root.get_texture().get_image().save_png(exchange.path_join(req.name + ".png"))
		var dst := exchange.path_join("%d.json" % last_request)
		var f := FileAccess.open(dst+".part", FileAccess.WRITE)
		f.store_line(JSON.stringify(row))
		f.close()
		DirAccess.rename_absolute(dst+".part",dst)
