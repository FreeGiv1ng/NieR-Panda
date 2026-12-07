extends VBoxContainer

const Style := preload("res://scripts/ui/purge_style.gd")
const Settings := preload("res://scripts/ui/purge_settings.gd")
const CONTROLS := "WASD 移动   ·   鼠标瞄准   ·   左键射击\n空格闪避   ·   右键净化   ·   E 交互\nEsc 暂停或返回上一级菜单"

var _settings: Settings
var _status: Label
var _first: Control


func setup(settings: Settings, desktop: bool, back: Callable) -> void:
	_settings = settings
	theme = Style.theme_for(desktop)
	add_theme_constant_override("separation", 8)
	var ink := Style.INK if desktop else Style.LIGHT
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(610, 260)
	add_child(tabs)
	var audio := _section(tabs, "音量")
	for i in Settings.BUSES.size():
		var row := _row(audio, ["主音量", "背景音乐", "游戏音效"][i], ink)
		var slider := HSlider.new()
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.allow_greater = false
		slider.value = _settings.levels[i]
		row.add_child(slider)
		var gain := Style.label("%d%%" % slider.value, 20, ink)
		gain.custom_minimum_size.x = 64
		gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(gain)
		slider.value_changed.connect(_change_volume.bind(i, gain))
		if i == 0:
			_first = slider
	var display := _section(tabs, "显示")
	var mode := OptionButton.new()
	mode.add_item("窗口")
	mode.add_item("全屏")
	mode.select(int(_settings.fullscreen))
	_row(display, "显示模式", ink).add_child(mode)
	var resolution := OptionButton.new()
	var choices := _settings.window_sizes()
	for choice in choices:
		resolution.add_item("%d × %d" % [choice.x, choice.y])
	resolution.select(choices.find(_settings.resolution))
	resolution.disabled = _settings.fullscreen
	_row(display, "窗口分辨率", ink).add_child(resolution)
	display.add_child(Style.label("全屏采用当前显示器分辨率，内容保留 16:9。", 19, ink))
	mode.item_selected.connect(func(index: int) -> void:
		_settings.fullscreen = index == 1
		_settings.apply_display()
		resolution.disabled = _settings.fullscreen
		_saved(_settings.save()))
	resolution.item_selected.connect(func(index: int) -> void:
		_settings.resolution = choices[index]
		_settings.apply_display()
		_saved(_settings.save()))
	var controls := _section(tabs, "操作说明")
	controls.add_child(Style.label(CONTROLS, 23, ink))
	_status = Style.label("", 18, ink)
	add_child(_status)
	if _settings.load_error != OK:
		_status.text = "设置读取失败，当前使用默认值。"
	var actions := HBoxContainer.new()
	add_child(actions)
	var reset := Button.new()
	reset.text = "恢复默认"
	actions.add_child(reset)
	reset.pressed.connect(func() -> void:
		var error := _settings.defaults()
		for child in get_children():
			remove_child(child)
			child.queue_free()
		setup(settings, desktop, back)
		_saved(error)
		_first.grab_focus())
	var done := Button.new()
	done.text = "返回"
	actions.add_child(done)
	done.pressed.connect(back)
	_focus_initial.call_deferred()


func _focus_initial() -> void:
	if is_instance_valid(_first) and _first.is_visible_in_tree():
		_first.grab_focus()


func _section(tabs: TabContainer, caption: String) -> VBoxContainer:
	var margin := Style.padding(18, 12, 18, 12)
	margin.name = caption
	tabs.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	return column


func _row(place: VBoxContainer, caption: String, ink: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var title := Style.label(caption, 22, ink)
	title.custom_minimum_size.x = 145
	row.add_child(title)
	place.add_child(row)
	return row


func _change_volume(value: float, index: int, gain: Label) -> void:
	_settings.volume(index, roundi(value))
	gain.text = "%d%%" % value
	_saved(_settings.save())


func _saved(error: Error) -> void:
	_status.text = "设置已保存" if error == OK else "设置已应用，但无法写入独立配置。"
