extends Control

signal scan_requested(confirmed: bool, skip_tutorial: bool)
signal continue_requested
signal report_requested
signal completion_retry_requested
signal report_closed
signal quit_requested
signal exit_confirmed
signal action_feedback

const Style := preload("res://scripts/ui/purge_style.gd")
const Settings := preload("res://scripts/ui/purge_settings.gd")
const SettingsPanel := preload("res://scripts/ui/purge_settings_panel.gd")
const MARK := preload("res://assets/ui/purge/purge.svg")
const ARCHIVE := preload("res://assets/ui/purge/archive.svg")
const WALLPAPER := "res://assets/ui/purge/lake.png"

var screen := ""
var entries := {}
var _settings: Settings
var _slot := {}
var _taught := false
var _page: VBoxContainer
var _rail_status: Label
var _footer: Label
var _hint: Label
var _settings_panel: SettingsPanel
var _first: Button
var _wallpaper: TextureRect


func setup(settings: Settings) -> void:
	_settings = settings
	theme = Style.theme_for(true)
	_wallpaper = TextureRect.new()
	_wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wallpaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := ColorRect.new()
	background.color = Color("#426f89")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_wallpaper)
	_wallpaper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(WALLPAPER):
		set_wallpaper(load(WALLPAPER))
	_desktop_icon(MARK, "PURGE", Vector2(59, 72))
	_desktop_icon(ARCHIVE, "查杀记录", Vector2(59, 217))
	_build_taskbar()
	_build_window()


func set_wallpaper(texture: Texture2D) -> void:
	_wallpaper.texture = texture


func _desktop_icon(texture: Texture2D, caption: String, at: Vector2) -> void:
	var icon := VBoxContainer.new()
	add_child(icon)
	icon.position = at
	icon.custom_minimum_size.x = 126
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := TextureRect.new()
	art.texture = texture
	art.custom_minimum_size = Vector2(70, 70)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.add_child(art)
	var label := Style.label(caption, 21, Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", Color("#182c3a"))
	label.add_theme_constant_override("outline_size", 6)
	icon.add_child(label)


func _build_taskbar() -> void:
	var bar := PanelContainer.new()
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -53
	bar.add_theme_stylebox_override("panel", Style.gradient(Color("#4282bd"), Color("#174478")))
	var row := HBoxContainer.new()
	bar.add_child(row)
	row.add_theme_constant_override("separation", 15)
	var start := PanelContainer.new()
	start.custom_minimum_size = Vector2(167, 53)
	start.add_theme_stylebox_override("panel", Style.gradient(Color("#65974b"), Color("#315f39")))
	row.add_child(start)
	var start_caption := Style.label("▦   开始", 24, Color.WHITE)
	start_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start.add_child(start_caption)
	var tab := PanelContainer.new()
	tab.custom_minimum_size = Vector2(206, 0)
	tab.add_theme_stylebox_override("panel", Style.panel(Color("#25578a"), Color("#81a9ce"), 1, 9))
	row.add_child(tab)
	tab.add_child(Style.label("PURGE", 20, Color("#f1f6ff"), true))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var tray := Style.label("安全工作台     ", 19, Color("#e9f4fd"))
	row.add_child(tray)


func _build_window() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -53
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1136, 734)
	var rim := Style.panel(Style.PAPER, Color("#26548c"), 5, 5)
	rim.set_corner_radius_all(6)
	rim.shadow_color = Color(0.03, 0.13, 0.23, 0.55)
	rim.shadow_size = 15
	rim.shadow_offset = Vector2(4, 8)
	frame.add_theme_stylebox_override("panel", rim)
	center.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	frame.add_child(column)
	var titlebar := PanelContainer.new()
	titlebar.add_theme_stylebox_override("panel", Style.gradient(Color("#619bde"), Color("#245898")))
	titlebar.custom_minimum_size.y = 47
	column.add_child(titlebar)
	var chrome := Style.padding(14, 0, 6, 0)
	titlebar.add_child(chrome)
	var title := HBoxContainer.new()
	chrome.add_child(title)
	var icon := TextureRect.new()
	icon.texture = MARK
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size.x = 31
	title.add_child(icon)
	var caption := Style.label("PURGE   /   深度查杀工具", 22, Color.WHITE)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(caption)
	var close := Button.new()
	close.text = "×"
	close.tooltip_text = "退出"
	close.custom_minimum_size = Vector2(37, 33)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.add_theme_color_override("font_color", Color.WHITE)
	close.add_theme_color_override("font_hover_color", Color.WHITE)
	close.add_theme_stylebox_override("normal", Style.panel(Color("#a65536"), Color("#efbf9a"), 1))
	close.add_theme_stylebox_override("hover", Style.panel(Color("#c26443"), Color("#ffe1b8"), 1))
	close.pressed.connect(func() -> void:
		action_feedback.emit()
		quit_requested.emit())
	title.add_child(close)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 0)
	column.add_child(split)
	var rail := PanelContainer.new()
	rail.custom_minimum_size.x = 309
	rail.add_theme_stylebox_override("panel", Style.gradient(Color("#d7e4ee"), Color("#c1d0d9")))
	split.add_child(rail)
	var rail_pad := Style.padding(30, 35, 20, 24)
	rail.add_child(rail_pad)
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 12)
	rail_pad.add_child(brand)
	var mark := TextureRect.new()
	mark.texture = MARK
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.custom_minimum_size = Vector2(99, 99)
	brand.add_child(mark)
	brand.add_child(Style.label("PURGE", 53, Color("#163759"), true))
	brand.add_child(Style.label("DEEP SYSTEM\nCLEANER", 25, Color("#294e6c"), true))
	var rest := Control.new()
	rest.size_flags_vertical = Control.SIZE_EXPAND_FILL
	brand.add_child(rest)
	brand.add_child(HSeparator.new())
	_rail_status = Style.label("", 18, Style.INK)
	_rail_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brand.add_child(_rail_status)
	var main_panel := Style.padding(36, 24, 36, 19)
	main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(main_panel)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 12)
	main_panel.add_child(_page)
	var footbar := PanelContainer.new()
	footbar.add_theme_stylebox_override("panel", Style.panel(Color("#dedbd0"), Color("#f9f5e9"), 1, 10))
	column.add_child(footbar)
	_footer = Style.label("", 18, Style.INK)
	footbar.add_child(_footer)


func _begin(mode: String, title: String, subtitle: String) -> void:
	screen = mode
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for child in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	entries.clear()
	_first = null
	_settings_panel = null
	_page.add_child(Style.label(title, 35, Style.INK))
	var note := Style.label(subtitle, 23, Style.INK)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(note)
	_page.add_child(HSeparator.new())
	_hint = Style.label("", 19, Color("#8e412e"))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.hide()
	_page.add_child(_hint)


func _action(caption: String, action: Callable, enabled := true) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 52
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = not enabled
	button.pressed.connect(func() -> void: action_feedback.emit())
	button.pressed.connect(action)
	_page.add_child(button)
	entries[caption] = button
	if enabled and _first == null:
		_first = button
		button.grab_focus()


func error(message: String) -> void:
	_hint.text = message
	_hint.show()


func show_menu(slot: Dictionary, taught: bool) -> void:
	_slot = slot
	_taught = taught
	_rail_status.text = "深度查杀执行单元\nCLEANER"
	_begin("menu", "查杀中心", "运行深度查杀，或从单槽执行记录恢复。")
	var state: String = slot.state
	_footer.text = slot_description(slot)
	_action("开始新游戏", _new_scan, state != "invalid")
	_action("继续游戏", func() -> void: continue_requested.emit(), state == "checkpoint")
	_action("查看查杀报告", func() -> void: report_requested.emit(), state == "completed")
	_action("设置", _show_settings)
	if state == "invalid":
		_action("重新读取存档", func() -> void: report_closed.emit())
	_action("退出", func() -> void: quit_requested.emit())


static func slot_description(slot: Dictionary) -> String:
	match slot.state:
		"checkpoint":
			return "%s  ·  %s  ·  已存生命 %d / %d" % [slot.snapshot.checkpoint, slot.snapshot.room, slot.snapshot.hp, slot.snapshot.max_hp]
		"completed": return "深度查杀已完成  ·  报告已保存"
		"invalid":
			match slot.error:
				"record_version": return "存档版本不兼容。请使用对应的游戏版本。"
				"record_open", "root_open", "root_is_file": return "存档读取异常。恢复文件或目录访问后可重新读取。"
			return "存档损坏或数据无效。原文件需单独处理。"
	return "尚无正式查杀记录"


func _new_scan() -> void:
	var replace: bool = _slot.state != "empty"
	if not replace and not _taught:
		scan_requested.emit(false, false)
		return
	_begin("new", "开始新游戏",
		"所选操作将覆盖有效的单槽查杀记录。"
		if replace else "外围教学已完成。请选择本次接入方式。")
	_action("覆盖记录并重新教学" if replace else "重新体验外围教学",
		func() -> void: scan_requested.emit(replace, false))
	if _taught:
		_action("覆盖记录并跳过已完成教学" if replace else "跳过已完成的外围教学",
			func() -> void: scan_requested.emit(replace, true))
	_action("返回查杀中心", show_menu.bind(_slot, _taught))


func _show_settings() -> void:
	_begin("settings", "设置", "声音、显示与操作说明")
	_settings_panel = SettingsPanel.new()
	_page.add_child(_settings_panel)
	_settings_panel.setup(_settings, true, show_menu.bind(_slot, _taught))


func show_report(saved: bool, current_run: bool) -> void:
	_rail_status.text = "执行单元 CLEANER\n查杀任务完成"
	_begin("report", "SYSTEM RESTORED", "深度查杀完成")
	_result_row("PANDA CORE", "根感染核心已清除")
	_result_row("感染网络", "关联感染已解除")
	_result_row("CLEANER", "深度查杀任务完成")
	_result_row("完成记录", "已保存" if saved else "保存失败  ·  旧有效存档保留", not saved)
	_footer.text = "查杀报告  /  SYSTEM RESTORED"
	if current_run and not saved:
		_action("重试保存完成记录", func() -> void: completion_retry_requested.emit())
		_action("返回查杀中心…", confirm_leave_report.bind(false))
	else:
		_action("返回查杀中心", func() -> void: report_closed.emit())


func _result_row(key: String, result: String, failed := false) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel(Color("#f7f5eb"), Color("#c1c7bc"), 1, 9))
	_page.add_child(panel)
	var content := HBoxContainer.new()
	panel.add_child(content)
	var nameplate := Style.label(key, 21, Style.INK)
	nameplate.custom_minimum_size.x = 200
	content.add_child(nameplate)
	content.add_child(Style.label(result, 21, Color("#8c3e2c") if failed else Color("#285e56")))


func confirm_leave_report(quitting: bool) -> void:
	_begin("leave_report", "完成记录尚未保存", "胜利已成立。离开后重新进入游戏，将恢复至原战前检查点。")
	_action("返回查杀报告", show_report.bind(false, true))
	if quitting:
		_action("确认退出", func() -> void: exit_confirmed.emit())
	else:
		_action("确认返回查杀中心", func() -> void: report_closed.emit())


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_ESCAPE:
		return
	match screen:
		"new", "settings": show_menu(_slot, _taught)
		"leave_report": show_report(false, true)
		_: return
	get_viewport().set_input_as_handled()
