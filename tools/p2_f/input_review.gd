extends "res://tools/p2_f/input_manual.gd"
## 附加在 P2-B 实际输入试件上的人工查看层，只读取原试件产生的结果。

var aim_line: Line2D
var status: Label
var previous_mode: int


func start() -> void:
	super()
	root.title = "NieR:Panda | F.4 物理鼠标与窗口"
	aim_line = Line2D.new()
	aim_line.width = 3.0
	aim_line.default_color = Color("#85d5e3")
	aim_line.show_behind_parent = true
	room.hud.add_child(aim_line)

	status = Label.new()
	status.position = Vector2(18, 14)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_theme_constant_override("outline_size", 5)
	status.add_theme_color_override("font_outline_color", Color("#202420"))
	root.add_child(status)
	previous_mode = DisplayServer.window_get_mode()
	root.focus_entered.connect(log_state.bind("focus_in"))
	root.focus_exited.connect(log_state.bind("focus_out"))
	log_state("ready")


func mode_name(mode: int) -> String:
	return ["窗口", "最小化", "最大化", "全屏", "独占全屏"][mode]


func log_state(event_name: String) -> void:
	var mode := DisplayServer.window_get_mode()
	var cursor := root.get_mouse_position()
	var mapped: Dictionary = room.map_pointer(cursor)
	print("F4_STATE ", JSON.stringify({
		"event": event_name, "engine_ms": Time.get_ticks_msec(), "window_mode": mode_name(mode),
		"dpi": DisplayServer.screen_get_dpi(root.current_screen), "focus": room.focused,
		"client_px": [root.size.x, root.size.y], "cursor_px": [cursor.x, cursor.y],
		"xz": mapped.xz if room.focused else null, "last_valid_xz": room.last_valid_xz,
		"accepted_clicks": room.accepted_clicks, "left_down": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
	}))


func handle_window_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		log_state.call_deferred("sample")
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		log_state("left_release")


func _process(_delta: float) -> bool:
	if not is_instance_valid(status):
		return false
	var mode := DisplayServer.window_get_mode()
	if mode != previous_mode:
		previous_mode = mode
		log_state("window_mode")
	var aim: Variant = room.last_valid_xz
	if aim != null:
		var camera: Camera3D = room.room.camera
		aim_line.points = PackedVector2Array([
			camera.unproject_position(Vector3.ZERO),
			camera.unproject_position(Vector3(aim[0], 0.0, aim[1])),
		])
	var mapped: Dictionary = room.map_pointer(root.get_mouse_position())
	var last_xz := "无" if aim == null else "(%.2f, %.2f)" % [aim[0], aim[1]]
	var region := "失焦" if not room.focused else ("内容区" if mapped.xz != null else "内容区外")
	status.text = "%s %d×%d　%s　最近有效 XZ %s\n左键%s　有效点击 %d　P 记录" % [
		mode_name(mode), root.size.x, root.size.y, region, last_xz,
		"按下" if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else "释放", room.accepted_clicks,
	]
	return false
