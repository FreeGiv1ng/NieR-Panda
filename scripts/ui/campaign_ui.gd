extends "res://scripts/ui/recovery_ui.gd"

signal software_requested
signal report_requested
signal window_exit_confirmed

const Style := preload("res://scripts/ui/purge_style.gd")
const Settings := preload("res://scripts/ui/purge_settings.gd")
const SettingsPanel := preload("res://scripts/ui/purge_settings_panel.gd")
const Desktop := preload("res://scripts/ui/purge_desktop.gd")
const Callout := preload("res://scripts/ui/player_callout.gd")
const Tuning := preload("res://scripts/combat/tuning.gd")
const FILES := ["R1.A", "R1.B", "R1.C"]
const OPENING := [
	"PURGE 常规查杀未能清除异常感染。",
	"深度查杀执行单元 CLEANER 已载入。",
	"正在接入外围扫描区域。",
]
const TAKEOVER := "中央连接中断，CLEANER 转入独立模式。\n在 CP-01 记录后，执行失败将回到最近的检查点。"

var formal := false
var awaiting_finale := false
var settings: Settings
var guide: Callout
var _seen := {}
var _shown_seconds := {}
var _objective := Label.new()
var _last_hint := ""
var _hint_age := 0.0
var _generation := -1
var _checkpoint_notice := ""
var _notice_until := 0
var _notice_generation := -1
var _notice_failure := &""
var _launch_age := 0.0
var _launch_lines := 0
var _report_generation := -1
var _settings_panel: SettingsPanel
var _leave_from := ""
var _leave_generation := -1
var _leave_feedback := ""
var _death_window_generation := -1
var _retry_generation := -1
var _death_window: Tween


func setup(controller: RefCounted) -> void:
	super.setup(controller)
	add_child(_objective)
	_objective.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_objective.offset_top = 28.0
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective.add_theme_font_size_override("font_size", 25)
	_objective.add_theme_color_override("font_color", Color("#fffdf0"))
	_objective.add_theme_color_override("font_outline_color", Color("#242925"))
	_objective.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color("#242925"))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -126.0
	_hint.offset_bottom = -70.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if formal:
		_objective.hide()
		_hint.hide()
		guide = Callout.new()
		add_child(guide)
		_shade.theme = Style.theme_for(false)
		_shade.color = Color(0.06, 0.08, 0.07, 0.72)
		_panel.add_theme_stylebox_override("panel", Style.panel(Color("#242b28"), Color("#9aab9e"), 2))
		_panel.custom_minimum_size.x = 720
		_body.custom_minimum_size.x = 670
		_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_title.add_theme_font_size_override("font_size", 39)
		flow.resolved.connect(_on_recovery_event)
		flow.session.lifecycle.connect(_on_lifecycle)


func _activate_checkpoint(id: String) -> void:
	var saved: bool = flow.save_checkpoint()
	if formal:
		if not saved:
			_notice("记录失败", 3.2, &"checkpoint")
		return
	_checkpoint_notice = id + " 已记录" if saved else id + " 记录失败 · 再按 E 重试"
	_notice_until = Time.get_ticks_msec() + 3000
	_notice_generation = flow.session.generation


func _process(delta: float) -> void:
	if formal:
		if not flow.session.active():
			return
		_process_formal(delta)
		return
	super._process(delta)
	if not flow.session.active():
		return
	_objective.visible = page.is_empty()
	if not _objective.visible:
		return
	if _notice_generation == flow.session.generation and Time.get_ticks_msec() < _notice_until:
		_hint.text = _checkpoint_notice
	elif not _hint.text.is_empty():
		_hint.text += "  ·  修复并记录"
	var message: String = flow.hint()
	if message != _last_hint or _generation != flow.session.generation:
		# Keep the objective below the progress or wave indicator.
		_objective.offset_top = 86.0 if flow.session.card in [&"R3",&"R5",&"R5-S",&"B"] else 28.0
		_last_hint = message
		_generation = flow.session.generation
		_hint_age = 0.0
		_objective.text = message
	_hint_age += delta
	if flow.phase in ["battle", "clear"] and _hint_age > 6.0:
		_objective.hide()


func begin_initialization(skipped: bool) -> void:
	_seen.clear()
	_shown_seconds.clear()
	flow.session.suspend_controls(true)
	_launch_age = 0
	_launch_lines = 1
	_page("initialization", "INITIALIZATION", OPENING[0])
	if skipped:
		_launch_lines = 2
		_body.text = OPENING[0] + "\n" + OPENING[1]
		_feedback.text = "已读取外围教学完成标记 · 直接接入异常现场"
		_feedback.show()
	var reveal := create_tween()
	reveal.tween_property(_panel, "modulate:a", 1.0, 0.28).from(0.35)


func _process_formal(delta: float) -> void:
	if page == "initialization":
		_launch_age += delta
		if _launch_lines == 1 and _launch_age >= 0.8:
			_launch_lines = 2
			_body.text += "\n" + OPENING[1]
		if _launch_lines == 2 and _launch_age >= 1.65 and flow.session.card == &"T1":
			_launch_lines = 3
			_body.text += "\n" + OPENING[2]
		if _launch_age >= 2.65:
			_dismiss()
			if flow.phase != "story":
				flow.session.suspend_controls(false)
		return
	if present_victory() or not page.is_empty() or present_failure():
		return
	if flow.phase == "story":
		_page("story", "CORRUPTION", TAKEOVER)
		_button("E   接管控制", _acknowledge)
		var glow := create_tween()
		glow.tween_property(_panel, "modulate", Color.WHITE, 0.55).from(Color("#dca18d"))
		return
	if flow.phase == "error":
		_page("run_error", "EXECUTION INTERRUPTED", flow.last_error)
		_button("返回软件", _confirm_return)
		return
	var s = flow.session
	var cleaner := s.room.get_node("Cleaner") as Node3D
	var camera: Camera3D = s.room.camera
	if flow.phase == "boss_intro":
		guide.follow(camera, cleaner, "", "PANDA CORE")
		return
	if s.suspended or flow.phase in ["extract", "reconstruct"]:
		guide.hide()
		return
	var notice: bool = _notice_generation == s.generation and Time.get_ticks_msec() < _notice_until
	var cp: String = flow.can_checkpoint()
	if notice and not _notice_failure.is_empty():
		var retry: bool = not cp.is_empty() if _notice_failure == &"checkpoint" else flow.can_transfer()
		guide.follow(camera, cleaner, "E" if retry else "", _checkpoint_notice + (" · 重试" if retry else ""), true)
	elif not cp.is_empty():
		guide.follow(camera, cleaner, "E", "修复并记录")
	elif flow.can_transfer():
		guide.follow(camera, cleaner, "E", "传输")
	elif notice:
		guide.follow(camera, cleaner, "", _checkpoint_notice)
	else:
		_teach(cleaner, camera, delta)


func _teach(cleaner: Node3D, camera: Camera3D, delta: float) -> void:
	var s = flow.session
	var cue := ""
	var prompt := ""
	var key := ""
	if s.card == &"T1" and flow.phase in ["prepare", "battle"]:
		if not cleaner.get("move_direction").is_zero_approx():
			_seen.move = true
		if not _seen.has("move"):
			cue = "move"
			key = "WASD"
			prompt = "移动"
		elif not _seen.has("shot"):
			cue = "shot"
			key = "左键"
			prompt = "射击"
	elif s.card == &"T2" and flow.phase in ["prepare", "battle"] and not _seen.has("dash"):
		cue = "dash"
		key = "空格"
		prompt = "闪避"
	elif s.card == &"R1" and not _seen.has("purify") and s.grid.progress("R1") == 0.0:
		if s.resources.energy >= Tuning.PULSE_COST and s.logic_seconds >= s.resources.pulse_ready:
			var here := Vector2(cleaner.position.x, cleaner.position.z)
			for id in FILES:
				if here.distance_to(Vector2(s.grid.zones[id].center)) <= Tuning.PULSE_RADIUS:
					cue = "purify"
					key = "右键"
					prompt = "净化文件"
					break
	if cue.is_empty():
		guide.hide()
		return
	# Leaving range, changing rooms or retrying never restarts the five-second budget.
	_shown_seconds[cue] = _shown_seconds.get(cue, 0.0) + delta
	if _shown_seconds[cue] >= 5.0:
		_seen[cue] = true
		guide.hide()
		return
	guide.follow(camera, cleaner, key, prompt)


func _acknowledge() -> void:
	if flow.interact():
		_dismiss()


func _current_objective() -> String:
	if flow.session.card == &"R5" and flow.phase == "clear":
		return "节点守护完成"
	if flow.session.card == &"T1" and flow.phase in ["prepare", "battle"]:
		return "歼灭射手  ·  WASD 移动 / 鼠标瞄准 / 左键射击\n射击消耗共享能量，松开左键后加快恢复。"
	return flow.hint()


func _notice(message: String, seconds: float, failure := &"") -> void:
	_checkpoint_notice = message
	_notice_until = Time.get_ticks_msec() + roundi(seconds * 1000)
	_notice_generation = flow.session.generation
	_notice_failure = failure


func _on_lifecycle(kind: StringName, _id: int, _gen: int, _sequence: int, _step: int, _seconds: float) -> void:
	match kind:
		&"session_ready":
			flow.session.combat.resolved.connect(_on_combat_event)
			flow.session.resources.recorded.connect(_on_action)
		&"cleanup_started", &"frame_entered":
			_notice_until = 0
			guide.hide()
			_clear_leave_context()


func _on_action(row: Dictionary) -> void:
	if row.accepted and row.kind in ["shot", "dash"]:
		_seen[row.kind] = true


func _on_combat_event(event: Dictionary) -> void:
	if event.type == "infection_pulse" and flow.session.card == &"R1" and flow.session.grid.progress("R1") > 0.0:
		_seen.purify = true


func _on_recovery_event(kind: StringName, generation: int, _at: float, detail: Dictionary) -> void:
	if generation != flow.session.generation:
		return
	match kind:
		&"checkpoint_committed":
			_notice(("正式查杀 · " if detail.id == "CP-01" else "") + str(detail.id) + " 已记录", 2.1)
		&"transfer_failed":
			_notice("传输失败", 3.2, &"transfer")


func _input(event: InputEvent) -> void:
	if formal and event is InputEventKey and event.pressed and not event.echo and flow.session.active():
		var handled := true
		match page:
			"story":
				if event.keycode == KEY_E:
					_acknowledge()
				else:
					handled = false
			"task", "settings", "retry_confirm", "return_confirm":
				if event.keycode == KEY_ESCAPE:
					_back_to_window()
				else:
					handled = false
			_:
				handled = false
		if handled:
			get_viewport().set_input_as_handled()
			return
	if not formal or flow.session.active() and page != "initialization":
		super._input(event)


func present_victory() -> bool:
	if not formal:
		return super.present_victory()
	if not flow.victory_locked:
		return false
	if awaiting_finale:
		guide.hide()
		return true
	if _report_generation != flow.session.generation:
		_report_generation = flow.session.generation
		_dismiss()
		page = "complete"
		guide.hide()
		report_requested.emit()
	return true


func _page(mode: String, title: String, body: String) -> void:
	_clear_settings()
	super._page(mode, title, body)
	_objective.hide()
	if formal:
		guide.hide()
		if _death_window != null:
			_death_window.kill()
		_shade.color.a = 0.72
		_panel.modulate = Color.WHITE


func _dismiss() -> void:
	_clear_settings()
	_clear_leave_context()
	super._dismiss()


func _clear_settings() -> void:
	if is_instance_valid(_settings_panel):
		_column.remove_child(_settings_panel)
		_settings_panel.queue_free()
		_settings_panel = null


func _pause_page() -> void:
	if formal:
		_page("pause", "EXECUTION PAUSED", _slot_summary(flow.slot_info()))
		_button("继续游戏", _close)
		_button("当前任务", _task)
		_button("设置", _show_settings)
		_button("主动重载", _retry_confirm)
		_button("返回软件", _confirm_return)
		return
	super._pause_page()
	_body.text += "\n\n" + flow.hint()


func _task() -> void:
	var task := _current_objective()
	_page("task", "CURRENT OBJECTIVE", "%s  /  %s\n\n%s" % [
		flow.session.room.sector, flow.session.card, task if not task.is_empty() else "继续前往下一任务区域。"])
	_button("返回暂停菜单", _pause_page)


func _show_settings() -> void:
	_page("settings", "SETTINGS", "")
	_settings_panel = SettingsPanel.new()
	_column.add_child(_settings_panel)
	_settings_panel.setup(settings, false, _back_to_window)


func _slot_summary(info: Dictionary) -> String:
	return Desktop.slot_description(info) if formal else super._slot_summary(info)


func _retry_confirm() -> void:
	if not formal:
		super._retry_confirm()
		return
	var tutorial: bool = flow.session.card in [&"T1", &"T2"]
	var slot: Dictionary = flow.slot_info()
	var note := "重新进入当前教学房，恢复 5 / 5 HP。" if tutorial else _slot_summary(slot)
	_page("retry_confirm", "RELOAD EXECUTION", note + "\n未保存的进度将回滚。")
	if tutorial or slot.state == "checkpoint":
		_button("确认重载", _reload_tutorial if tutorial else _retry)
	_button("返回", _pause_page)


func _reload_tutorial() -> void:
	if flow.reload_tutorial():
		_dismiss()
	else:
		_error()


func _show_failure(reason: String) -> void:
	if not formal:
		super._show_failure(reason)
		return
	var slot: Dictionary = flow.slot_info()
	var tutorial: bool = flow.session.card in [&"T1", &"T2"]
	var recovery_info := "%s 入口 · 恢复生命 5 / 5" % flow.session.card if tutorial else _slot_summary(slot)
	# Keep only the right to re-read for this failure. A retry still validates the live slot.
	if slot.state in ["checkpoint", "invalid"]:
		_retry_generation = flow.session.generation
	var temporarily_missing: bool = slot.state == "empty" and _retry_generation == flow.session.generation
	if temporarily_missing and not tutorial:
		recovery_info = "暂时无法读取检查点。恢复存档目录后可重新执行。"
	if not tutorial and slot.state == "checkpoint" and slot.snapshot.checkpoint == "CP-BOSS":
		recovery_info += "\n将从 CP-BOSS 恢复，PANDA CORE 的三阶段重新执行。"
	var reason_text := "守护节点已毁坏。" if reason == "node_destroyed" else "CLEANER 的生命已耗尽。"
	_page("failure", "DEFENSE FAILED" if reason == "node_destroyed" else "EXECUTION FAILED",
		"%s\n\n%s\n未保存的房间、感染及物品状态将回滚。" % [reason_text, recovery_info])
	if tutorial or slot.state in ["checkpoint", "invalid"] or temporarily_missing:
		_button("重新执行", _retry)
	_button("设置", _show_settings)
	_button("返回软件", _confirm_return)
	if reason == "player_dead" and _death_window_generation != flow.session.generation:
		_death_window_generation = flow.session.generation
		_death_window = create_tween().set_parallel()
		_death_window.tween_property(_shade, "color:a", 0.72, 0.80).from(0.12)
		_death_window.tween_property(_panel, "modulate:a", 1.0, 0.74).from(0.12)


func _confirm_return() -> void:
	_return_page(false)


func request_window_close() -> void:
	if not flow.session.active() or page in ["initialization", "story", "return_confirm"]:
		return
	if page.is_empty() and flow.failure_reason().is_empty() and not flow.pause():
		return
	_return_page(true)


func _return_page(quitting: bool) -> void:
	_leave_from = page
	_leave_generation = flow.session.generation
	_leave_feedback = _feedback.text if _feedback.visible else ""
	_page("return_confirm", "RETURN TO PURGE", "返回软件将丢弃当前未保存的进度。已成功记录的检查点保留。")
	if quitting:
		_body.text = "退出将丢弃当前未保存的进度。已成功记录的检查点保留。"
		_button("确认退出", func() -> void: window_exit_confirmed.emit())
	else:
		_button("确认返回", func() -> void: software_requested.emit())
	_button("取消", _back_to_window)


func _back_to_window() -> void:
	var from_confirmation: bool = page == "return_confirm" and _leave_generation == flow.session.generation
	var previous := _leave_from if from_confirmation else "pause"
	var feedback := _leave_feedback if from_confirmation else ""
	_clear_leave_context()
	if not flow.session.active():
		_dismiss()
		return
	var failure: String = flow.failure_reason()
	if not failure.is_empty():
		_show_failure(failure)
		if previous == "failure" and not feedback.is_empty():
			_feedback.text = feedback
			_feedback.show()
		return
	match previous:
		"": _close()
		"run_error": _dismiss()
		"task": _task()
		"settings": _show_settings()
		"retry_confirm": _retry_confirm()
		_: _pause_page()


func _clear_leave_context() -> void:
	_leave_from = ""
	_leave_generation = -1
	_leave_feedback = ""


func open_software() -> void:
	_dismiss()
	if formal:
		guide.hide()
	_hint.text = ""
	_checkpoint_notice = ""
	_objective.hide()
	_notice_until = 0


func offer_continue() -> void:
	if flow.slot_info().state == "empty" and flow.tutorial_completed() and flow.pause():
		_page("startup", "SCAN ACCESS", "外围教学已完成。可以再次执行教学，或前往系统异常现场。")
		_button("重新体验教学", _new_game.bind(false))
		_button("跳过已完成教学", _new_game.bind(true))
	else:
		super.offer_continue()
