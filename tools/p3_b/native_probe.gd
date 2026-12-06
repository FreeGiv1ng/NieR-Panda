extends SceneTree

# Sidecar for the production Main scene. Only the host drives gameplay inputs.
class AppActivity extends Node:
	var events: Array[Dictionary] = []

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
			events.append({"us": Time.get_ticks_usec(), "focus": what == NOTIFICATION_APPLICATION_FOCUS_IN})

var app := AppActivity.new()
var main: Node
var player: Node
var exchange: String
var last_request := 0
var observing := false
var stamps := PackedInt64Array()
var focus_log: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


func vector2(v: Vector2) -> Array:
	return [v.x, v.y]


func vector3(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func sample() -> Dictionary:
	var xform := root.get_final_transform()
	return {
		"us": Time.get_ticks_usec(), "step": main.session.physics_step, "generation": main.session.generation,
		"client": vector2(root.size), "origin_px": vector2(xform.origin),
		"content_size_px": vector2(xform * Vector2(1920,1080) - xform.origin),
		"actual_pointer_logical": vector2(root.get_mouse_position()),
		"player_pointer_logical": vector2(player.pointer_position),
		"pointer_valid": player.pointer_valid, "primary_held": player.primary_held,
		"position": vector3(player.global_position), "velocity": vector3(player.motion_velocity),
		"move": vector3(player.move_direction), "aim": vector3(player.aim_direction),
		"aim_point": vector3(player.aim_point), "focus": root.has_focus(), "display_focus": DisplayServer.window_is_focused(root.get_window_id()),
		"app_events": app.events.duplicate(), "window_events": focus_log.duplicate(), "window_mode": root.mode,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
	}


func focus_change(gained: bool) -> void:
	focus_log.append({"us": Time.get_ticks_usec(), "focus": gained})


func after_draw() -> void:
	if observing:
		stamps.append(Time.get_ticks_usec())


func run() -> void:
	exchange = OS.get_cmdline_user_args()[0]
	main = load("res://main.tscn").instantiate()
	root.add_child(app)
	root.add_child(main)
	player = main.session.room.get_node("Cleaner")
	root.focus_entered.connect(focus_change.bind(true))
	root.focus_exited.connect(focus_change.bind(false))
	RenderingServer.frame_post_draw.connect(after_draw)
	while true:
		await process_frame
		var cmd_path := exchange.path_join("command-%d.json" % (last_request + 1))
		if not FileAccess.file_exists(cmd_path):
			continue
		var command_file := FileAccess.open(cmd_path, FileAccess.READ)
		if command_file == null:
			continue
		var envelope := JSON.new()
		var parse_error := envelope.parse(command_file.get_as_text())
		command_file.close()
		if parse_error != OK:
			continue
		var request: Dictionary = envelope.data
		if int(request.id) <= last_request:
			continue
		last_request = int(request.id)
		var extras := {}
		match request.op:
			"config":
				extras = {"engine": Engine.get_version_info().string,
					"adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
					"renderer": RenderingServer.get_current_rendering_method(), "msaa": root.msaa_3d,
					"viewport": vector2(root.get_texture().get_size()),
					"screens": DisplayServer.get_screen_count(), "dpi": DisplayServer.screen_get_dpi(),
					"refresh": DisplayServer.screen_get_refresh_rate(), "vsync": DisplayServer.window_get_vsync_mode(),
					"physics_hz": Engine.physics_ticks_per_second,
					"hwnd": DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)}
			"fullscreen":
				root.mode = Window.MODE_FULLSCREEN if request.on else Window.MODE_WINDOWED
				for i in 8:
					await RenderingServer.frame_post_draw
			"shot":
				await RenderingServer.frame_post_draw
				extras["png_error"] = root.get_texture().get_image().save_png(exchange.path_join("room.png"))
			"start_frames":
				stamps.clear()
				observing = true
			"end_frames":
				observing = false
				var csv := FileAccess.open(exchange.path_join("frames.csv"), FileAccess.WRITE)
				csv.store_line("frame,end_us,interval_us")
				for i in range(1,stamps.size()):
					csv.store_line("%d,%d,%d" % [i,stamps[i],stamps[i]-stamps[i-1]])
				csv.close()
				extras["intervals"] = stamps.size() - 1
			"reset":
				var old_player: WeakRef = weakref(player)
				var old_room: WeakRef = weakref(main.session.room)
				extras["reset_ok"] = main.session.reset_for_test()
				player = main.session.room.get_node("Cleaner")
				await physics_frame
				extras["old_player_gone"] = old_player.get_ref() == null
				extras["old_room_gone"] = old_room.get_ref() == null
			"focus_log":
				extras["focus_changes"] = focus_log
		var row := sample()
		row.merge(extras)
		row["id"] = last_request
		var result_path := exchange.path_join("%d.json" % last_request)
		var f := FileAccess.open(result_path + ".part", FileAccess.WRITE)
		f.store_string(JSON.stringify(row))
		f.close()
		DirAccess.rename_absolute(result_path + ".part", result_path)
