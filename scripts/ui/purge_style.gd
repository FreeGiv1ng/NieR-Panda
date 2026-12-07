extends RefCounted

const INK := Color("#172d47")
const PAPER := Color("#ece9dc")
const DARK := Color("#242b28")
const LIGHT := Color("#e9e5d8")

static var _body: Font
static var _mono: Font


static func body() -> Font:
	if _body == null:
		_body = _font("NotoSansSC-Regular.otf", ["Noto Sans SC", "Microsoft YaHei UI"])
	return _body


static func mono() -> Font:
	if _mono == null:
		_mono = _font("IBMPlexMono-Regular.ttf", ["IBM Plex Mono", "Cascadia Mono", "Consolas"])
	return _mono


static func _font(file: String, fallback: PackedStringArray) -> Font:
	var path := "res://assets/ui/purge/fonts/" + file
	if ResourceLoader.exists(path):
		return load(path) as Font
	var system := SystemFont.new()
	system.font_names = fallback
	return system


static func panel(fill: Color, border: Color, width := 1, inset := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, inset)
	return box


static func gradient(top: Color, bottom: Color) -> StyleBoxTexture:
	var colors := Gradient.new()
	colors.colors = PackedColorArray([top, bottom])
	var texture := GradientTexture2D.new()
	texture.gradient = colors
	texture.fill_to = Vector2.DOWN
	texture.width = 2
	texture.height = 64
	var box := StyleBoxTexture.new()
	box.texture = texture
	return box


static func theme_for(desktop: bool) -> Theme:
	var theme := Theme.new()
	theme.default_font = body()
	theme.default_font_size = 23
	var ink := INK if desktop else LIGHT
	for kind in [&"Label", &"Button", &"OptionButton", &"CheckButton", &"PopupMenu"]:
		for state in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
			theme.set_color(state, kind, ink)
		theme.set_color(&"font_disabled_color", kind, Color("#686d6b") if desktop else Color("#a5aaa3"))
	for kind in [&"Button", &"OptionButton", &"CheckButton"]:
		for state in [&"normal", &"hover", &"pressed", &"disabled"]:
			var fill := Color("#e5e1d0") if desktop else Color("#35403a")
			if state == &"hover":
				fill = Color("#fffaf0") if desktop else Color("#476253")
			elif state == &"pressed":
				fill = Color("#b9cce1") if desktop else Color("#2b4b3f")
			var box := panel(fill, Color("#7b8180") if desktop else Color("#66796d"), 1, 12)
			if desktop:
				box.set_border_width(SIDE_RIGHT, 2)
				box.set_border_width(SIDE_BOTTOM, 2)
				box.shadow_color = Color(1, 1, 1, 0.85)
				box.shadow_size = 1
				box.shadow_offset = Vector2(-1, -1)
				box.set_corner_radius_all(3)
			theme.set_stylebox(state, kind, box)
		var focus := panel(Color.TRANSPARENT, Color("#4e8ac4") if desktop else Color("#c3ded0"), 2)
		focus.draw_center = false
		theme.set_stylebox(&"focus", kind, focus)
	theme.set_stylebox(&"panel", &"PopupMenu", panel(PAPER if desktop else DARK, ink, 1, 8))
	theme.set_stylebox(&"hover", &"PopupMenu", panel(Color("#ccdced") if desktop else Color("#4b6254"), ink, 0))
	theme.set_stylebox(&"slider", &"HSlider", panel(Color("#adb4b1") if desktop else DARK, ink, 1, 4))
	theme.set_stylebox(&"grabber_area", &"HSlider", panel(Color("#719dc8") if desktop else Color("#547464"), ink, 0, 4))
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", panel(Color("#477eaf") if desktop else Color("#779887"), ink, 0, 4))
	var knob := _slider_knob(desktop)
	theme.set_icon(&"grabber", &"HSlider", knob)
	theme.set_icon(&"grabber_highlight", &"HSlider", knob)
	theme.set_stylebox(&"panel", &"TabContainer", panel(Color("#f4f1e7") if desktop else DARK,
		Color("#888e87") if desktop else Color("#66796d"), 1))
	for state: StringName in [&"tab_selected", &"tab_unselected", &"tab_hovered", &"tab_disabled"]:
		var selected := state == &"tab_selected"
		var fill := Color("#faf8ed") if selected else Color("#dcd8cb")
		if not desktop:
			fill = Color("#4b6254") if selected else Color("#333e36")
		var tab := panel(fill, Color("#898d83") if desktop else Color("#66796d"), 1, 11)
		tab.corner_radius_top_left = 4
		tab.corner_radius_top_right = 4
		theme.set_stylebox(state, &"TabContainer", tab)
		var font_color := StringName("font_%s_color" % str(state).trim_prefix("tab_"))
		theme.set_color(font_color, &"TabContainer", ink)
	return theme


static func _slider_knob(desktop: bool) -> Texture2D:
	var bitmap := Image.create_empty(16, 22, false, Image.FORMAT_RGBA8)
	bitmap.fill(Color("#627075") if desktop else Color("#a3b6a9"))
	bitmap.fill_rect(Rect2i(1, 1, 14, 20), Color("#f4efe0") if desktop else Color("#4b6254"))
	for x in [5, 8, 11]:
		bitmap.fill_rect(Rect2i(x, 7, 1, 8), Color("#9ba198") if desktop else Color("#90ab9a"))
	return ImageTexture.create_from_image(bitmap)


static func label(value: String, size: int, color: Color, technical := false) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	if technical:
		item.add_theme_font_override("font", mono())
	return item


static func padding(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	return margin
