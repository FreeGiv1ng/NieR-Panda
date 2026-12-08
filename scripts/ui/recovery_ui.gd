extends CanvasLayer

signal action_feedback

# One input surface for both the production session and isolated lab. The run
# controller owns the modal lock, save transactions and generation changes.
var flow: RefCounted
var page := ""
var last_restore := {}
var _shade := ColorRect.new()
var _title := Label.new()
var _body := Label.new()
var _feedback := Label.new()
var _buttons := HBoxContainer.new()
var _hint := Label.new()
var _panel: PanelContainer
var _column: VBoxContainer
var _focus_button: Button
var _failure_generation := -1
var _new_return := ""

func setup(controller: RefCounted) -> void:
	flow = controller
	layer = 20
	_hint.position = Vector2(720, 950)
	_hint.add_theme_font_size_override("font_size", 28)
	add_child(_hint)
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.04, 0.05, 0.06, 0.82)
	var center := CenterContainer.new()
	_shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	_panel = panel
	var pad := MarginContainer.new()
	panel.add_child(pad)
	for edge in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + edge, 32)
	var column := VBoxContainer.new()
	pad.add_child(column)
	_column = column
	column.add_theme_constant_override("separation", 18)
	for widget in [_title, _body, _feedback, _buttons]:
		column.add_child(widget)
	_title.add_theme_font_size_override("font_size", 34)
	_body.add_theme_font_size_override("font_size", 24)
	_feedback.add_theme_font_size_override("font_size", 20)
	_feedback.modulate = Color("ffcca3")
	_buttons.add_theme_constant_override("separation", 14)
	_shade.hide()

func _process(_delta: float) -> void:
	if flow == null or not flow.session.active():
		return
	if present_victory():
		return
	if page.is_empty():
		if present_failure():
			return
		var id: String = flow.can_checkpoint()
		_hint.text = "" if id.is_empty() else "E   " + id + "   检查点"
	else:
		_hint.text = ""

func present_victory() -> bool:
	if not flow.victory_locked or page in ["complete", "new_confirm"]:
		return false
	_completion_page()
	return true


func present_failure() -> bool:
	if not page.is_empty() or flow.session.generation == _failure_generation:
		return false
	var reason: String = flow.failure_reason()
	if reason.is_empty():
		return false
	_failure_generation = flow.session.generation
	_show_failure(reason)
	return true

func _input(event: InputEvent) -> void:
	if flow == null or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.keycode
	var id: String = flow.can_checkpoint() if key == KEY_E and page.is_empty() else ""
	if not id.is_empty():
		_activate_checkpoint(id)
	elif key == KEY_ESCAPE:
		if page in ["checkpoint", "pause"]:
			_close()
		elif page == "retry_confirm":
			_pause_page()
		elif page == "new_confirm":
			_back()
		elif page.is_empty() and flow.failure_reason().is_empty() and flow.pause():
			_pause_page()
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()

func _activate_checkpoint(_id: String) -> void:
	var info: Dictionary = flow.preview()
	if not info.is_empty():
		_checkpoint(info)


func _page(mode: String, title: String, body: String) -> void:
	page = mode
	_title.text = title
	_body.text = body
	_feedback.text = ""
	_feedback.hide()
	_hint.text = ""
	for old in _buttons.get_children():
		_buttons.remove_child(old)
		old.queue_free()
	_focus_button = null
	_shade.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _button(caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(func() -> void: action_feedback.emit())
	button.pressed.connect(action)
	_buttons.add_child(button)
	if _focus_button == null:
		_focus_button = button
		button.grab_focus()

func _checkpoint(info: Dictionary) -> void:
	var latest := str(info.latest)
	var previous := "尚无有效记录" if latest.is_empty() else "%s  ·  已存 %d HP" % [latest, info.record_hp]
	var details := "当前生命 %d / %d     修复后 %d / %d\n最近有效检查点    %s\n确认后以本次记录覆盖单槽中的有效进度。" % [
		info.hp, info.max_hp, info.after, info.max_hp, previous]
	if info.optional:
		details += "\n跳过将放弃此次 %d HP 修复。再试将返回 %s（%s），\n从该点至今的房间、感染和物品进度将回滚。" % [
			info.after - info.hp, latest, info.restore_room]
	_page("checkpoint", info.id + "    检查点", details)
	_button("修复并记录", _confirm)
	if info.optional:
		_button("跳过此点", _skip)
	_button("取消", _close)

func _confirm() -> void:
	if flow.confirm():
		_dismiss()
	else:
		_error()

func _skip() -> void:
	if flow.skip():
		_dismiss()
	else:
		_error()

func _error() -> void:
	_feedback.text = "操作未完成  ·  " + str(flow.last_error)
	_feedback.show()

func _close() -> void:
	flow.cancel()
	_dismiss()

func _dismiss() -> void:
	page = ""
	if is_instance_valid(_focus_button):
		_focus_button.release_focus()
		_focus_button = null
	_feedback.text = ""
	_feedback.hide()
	_shade.hide()

func _slot_summary(info: Dictionary) -> String:
	if info.state == "invalid":
		return "存档读取失败  ·  " + str(info.error)
	if info.state == "completed":
		return "此记录已完成查杀。"
	if info.state != "checkpoint":
		return "尚无有效检查点。"
	var snap: Dictionary = info.snapshot
	return "%s  ·  %s  ·  已存生命 %d / %d" % [snap.checkpoint, snap.room, snap.hp, snap.max_hp]

func _pause_page() -> void:
	var info: Dictionary = flow.slot_info()
	_page("pause", "已暂停", _slot_summary(info))
	_button("返回游戏", _close)
	if info.state == "checkpoint":
		_button("加载最近检查点", _retry_confirm)
	if info.state != "invalid":
		_button("新游戏", _new_confirm)

func offer_continue() -> void:
	var info: Dictionary = flow.slot_info()
	if info.state == "empty" or not flow.pause():
		return
	_page("startup", "查杀记录", _slot_summary(info))
	if info.state == "checkpoint":
		_button("继续游戏", _retry)
	if info.state != "invalid":
		_button("新游戏", _new_confirm)
	else:
		_button("重新读取", offer_continue)

func _retry_confirm() -> void:
	_page("retry_confirm", "加载最近有效检查点", _slot_summary(flow.slot_info()) + "\n将回滚此后未记录的房间、生命、感染与物品。")
	_button("确认加载", _retry)
	_button("返回", _pause_page)

func _show_failure(reason: String) -> void:
	var info: Dictionary = flow.slot_info()
	var rollback := _slot_summary(info) + "\n重试将重建该点以后的战斗，回滚尚未记录的进度。"
	if flow.session.card in [&"T1",&"T2"]:
		rollback = "%s  ·  重试恢复本教学房入口，5 / 5 HP 与本房配置能量。" % flow.session.card
	_page("failure", "DEFENSE FAILED  ·  守护节点毁坏" if reason == "node_destroyed" else "EXECUTION FAILED  ·  CLEANER 失去生命",
			rollback)
	if info.state == "checkpoint" or flow.session.card in [&"T1", &"T2"]:
		_button("重新执行", _retry)
	elif info.state != "invalid":
		_button("新游戏", _new_confirm)
	else:
		_button("重新读取", _retry)

func _new_confirm() -> void:
	_new_return = page
	_page("new_confirm", "开始新游戏", "确认后重置本局和有效进度。已完成的教学标记将保留。")
	_button("从 T1 开始", _new_game.bind(false))
	if flow.tutorial_completed():
		_button("跳过已完成教学", _new_game.bind(true))
	_button("返回", _back)

func _back() -> void:
	if _new_return == "startup":
		offer_continue()
	elif _new_return == "complete":
		_completion_page()
	elif not flow.failure_reason().is_empty():
		_show_failure(flow.failure_reason())
	else:
		_pause_page()

func _completion_page() -> void:
	var committed: bool = flow.completion_saved
	_page("complete", "查杀完成", "完成状态已写入本局记录。" if committed else "完成状态尚未写入。现在退出，下次启动将恢复至战前检查点。")
	if committed:
		_button("新游戏", _new_confirm)
	else:
		_button("重试写入", _retry_completion)

func _retry_completion() -> void:
	if flow.retry_completion():
		_completion_page()
	else:
		_error()

func _new_game(skip_tutorial: bool) -> void:
	if flow.new_game(true, skip_tutorial):
		_failure_generation = -1
		_dismiss()
	else:
		_error()

func _retry() -> void:
	var start := Time.get_ticks_usec()
	if not flow.retry():
		_error()
		return
	_failure_generation = -1
	_dismiss()
	last_restore = {"confirm_us":start, "control_us":Time.get_ticks_usec(),
		"generation":flow.session.generation, "phases":flow.restore_metrics.duplicate(true)}
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_first_draw.bind(flow.session.generation), CONNECT_ONE_SHOT)

func _first_draw(generation: int) -> void:
	if generation == last_restore.get("generation"):
		last_restore["draw_us"] = Time.get_ticks_usec()
