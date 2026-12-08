extends SceneTree

const Practice := preload("res://tools/p5_wave1/practice.gd")
const Store := preload("res://scripts/recovery/checkpoint_store.gd")
const Recovery := preload("res://scripts/recovery/run_recovery.gd")
const AudioDrain := preload("res://tools/p5_wave2/audio_drain.gd")

var _game: Node
var _passes := 0
var _failures := 0
var _output: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_output = OS.get_cmdline_user_args()[0]
	_game = Practice.mount(root, _output, "empty")
	if _game == null:
		quit(2)
		return
	_check("new profile starts with no room or checkpoint", not _game.session.active() and _game.flow.slot_info().state == "empty")
	_check("no tutorial shortcut without a valid marker", not _game.flow.tutorial_completed())
	_game._begin_scan(false, true)
	_check("request to skip without marker starts real T1", _game.session.card == &"T1")
	_game._open_software()
	var path: String = _game.slot_directory
	_game.flow._write_marker("tutorial.flag", Recovery.MARKER)
	_game._open_software()
	_entry("开始新游戏").pressed.emit()
	_check("marker enables replay and skip routes", _entry("重新体验外围教学") != null and _entry("跳过已完成的外围教学") != null)
	_entry("跳过已完成的外围教学").pressed.emit()
	_check("skip reaches CORRUPTION without forged T2 or CP-01", _game.session.card == &"STORY"
		and _game.session.grid.room_terminal("T2") != "success" and _game.flow.slot_info().state == "empty")
	_game._open_software()
	_check("storage fixture loaded", Practice.copy_record(path, "data"))
	_game._open_software()
	_entry("开始新游戏").pressed.emit()
	var existing: Dictionary = _game.flow.slot_info()
	_check("replacement requires confirmation", existing.state == "checkpoint" and _game.desktop.screen == "new")
	_entry("返回查杀中心").pressed.emit()
	_entry("继续游戏").pressed.emit()
	_check("continue restores CP-01 and five live cells, preserving slot",
		_game.session.card == &"STORY" and _game.session.combat.max_hp == 5 and _game.flow.slot_info() == existing)
	_key(KEY_ESCAPE)
	_ui_action("当前任务")
	_check("current objective is available without advancing time", _game.session.suspended and _game.ui.page == "task")
	_key(KEY_ESCAPE)
	_ui_action("主动重载")
	var generation: int = _game.session.generation
	_check("reload confirmation retains current generation", _game.ui.page == "retry_confirm" and _game.session.generation == generation)
	_ui_action("确认重载")
	_check("active reload creates a new generation", _game.session.generation > generation and _game.ui.page.is_empty())
	_key(KEY_ESCAPE)
	_ui_action("返回软件")
	_check("return requires confirmation and preserves checkpoint", _game.ui.page == "return_confirm" and _game.flow.slot_info() == existing)
	_ui_action("确认返回")
	_check("return cleans session and keeps record", _game.desktop.visible and not _game.session.active() and _game.flow.slot_info() == existing)
	_invalid_slot(path, existing)
	await AudioDrain.run(self, _game)
	_game.free()
	if DisplayServer.get_name() != "headless":
		await _native_input()
	print("P5 CHECKS ", _passes, " passed, ", _failures, " failed")
	quit(int(_failures > 0))


func _invalid_slot(path: String, existing: Dictionary) -> void:
	var fixture: String = path.path_join(Store._name(existing.generation)).path_join(Store.RECORD)
	var raw := FileAccess.get_file_as_bytes(fixture)
	var schema: Dictionary = existing.snapshot.duplicate(true)
	schema.version = 999
	_write(fixture, Store._encode(existing.generation, schema))
	_game._open_software()
	_check("incompatible record is distinct and locked", _game.flow.slot_info().error == "record_version"
		and _entry("开始新游戏").disabled and _entry("继续游戏").disabled and _entry("查看查杀报告").disabled)
	_write(fixture, "broken".to_ascii_buffer())
	_game._open_software()
	_check("corrupt record is locked", _game.flow.slot_info().error == "record_length" and _entry("开始新游戏").disabled)
	var renamed := DirAccess.rename_absolute(fixture, fixture + ".hold")
	_game._open_software()
	_check("read failure is distinct and locked", renamed == OK and _game.flow.slot_info().error == "record_open"
		and _entry("开始新游戏").disabled)
	_write(fixture, raw)
	_entry("重新读取存档").pressed.emit()
	_check("reread restores legal menu states", _game.flow.slot_info() == existing and not _entry("继续游戏").disabled)


func _native_input() -> void:
	_game = Practice.mount(root, _output, "empty")
	root.size = Vector2i(1000, 800)
	await create_timer(0.15).timeout
	var transform := root.get_final_transform()
	var button := _entry("开始新游戏")
	var logical := button.get_global_rect().get_center()
	var black := Vector2(root.size.x * 0.5, 16)
	_click(black)
	_check("black letterbox cannot activate main-menu buttons", not _game.session.active()
		and not Rect2(Vector2.ZERO, root.content_scale_size).has_point(transform.affine_inverse() * black))
	_click(transform * logical)
	_check("real window coordinates activate the centered button", _game.session.active() and _game.ui.page == "initialization")
	while _game.ui.page == "initialization":
		await process_frame
	var player = _game.session.room.get_node("Cleaner")
	player._enter_window()
	var center := transform * Vector2(960, 500)
	_move(center)
	var aim: Vector3 = player.aim_direction
	var valid: bool = player.pointer_valid
	_move(black)
	_check("black letterbox invalidates pointer without changing last aim",
		valid and not player.pointer_valid and player.aim_direction.is_equal_approx(aim))
	_move(center)
	var other := Window.new()
	other.title = "PURGE focus verification"
	other.size = Vector2i(300, 180)
	root.add_child(other)
	other.grab_focus()
	await create_timer(0.2).timeout
	var released: bool = not player.pointer_valid
	other.hide()
	root.grab_focus()
	await create_timer(0.2).timeout
	player._enter_window()
	_move(center)
	_check("native focus loss clears pointer and return revalidates it", released and player.pointer_valid)
	other.queue_free()
	print("DISPLAY ", root.size, " at ", DisplayServer.screen_get_dpi(), " dpi, transform ", transform)
	_game._open_software()
	await AudioDrain.run(self, _game)
	_game.free()


func _entry(text: String) -> Button:
	return _game.desktop.entries.get(text)


func _ui_action(text: String) -> void:
	for child in _game.ui._buttons.get_children():
		if child.text == text:
			child.pressed.emit()
			return
	_check("missing action " + text, false)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func _click(at: Vector2) -> void:
	_move(at)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event)


func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	root.push_input(event)


func _write(path: String, data: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_buffer(data)
		file.close()


func _check(label: String, ok: bool) -> void:
	_passes += int(ok)
	_failures += int(not ok)
	print("PASS " if ok else "FAIL ", label)
