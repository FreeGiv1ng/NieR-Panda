extends Control

const Style := preload("res://scripts/ui/purge_style.gd")
const INK := Color("#182422")
const LIGHT := Color("#fffbed")
const ACCENT := Color("#bff3d8")
const ALERT := Color("#ffc297")
const HEIGHT := 54.0
const SIZE := 26

var key_text := ""
var caption := ""
var origin := Vector2.ZERO
var tip := Vector2.ZERO
var elbow := Vector2.ZERO
var panel := Rect2()
var _key_width := 0.0
var _failed := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func follow(camera: Camera3D, cleaner: Node3D, shortcut: String, message: String, failed := false) -> void:
	var point := cleaner.global_position + Vector3.UP * 0.58
	if camera.is_position_behind(point):
		hide()
		return
	origin = camera.unproject_position(point)
	if not Rect2(Vector2.ZERO, size).has_point(origin):
		hide()
		return
	if caption != message or key_text != shortcut:
		caption = message
		key_text = shortcut
		var font := Style.body()
		_key_width = 0.0 if key_text.is_empty() else maxf(38, ceilf(font.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x) + 18)
		panel.size = Vector2(ceilf(font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x) + 32, HEIGHT)
		if _key_width > 0:
			panel.size.x += _key_width + 10
	_failed = failed
	_place()
	show()
	queue_redraw()


func _place() -> void:
	# Work in the same fixed viewport coordinates as the reticle, including letterboxing.
	var side := 1.0 if origin.x + 88.0 + panel.size.x <= size.x - 24 else -1.0
	var rise := -116.0 if origin.y >= 140.0 else 66.0
	elbow = (origin + Vector2(88.0 * side, rise)).round()
	tip = origin + origin.direction_to(elbow) * 24.0
	panel.position = elbow - Vector2(panel.size.x if side < 0 else 0.0, 0.0)


func _draw() -> void:
	var tint := ALERT if _failed else ACCENT
	var end := Vector2(panel.end.x if elbow.x == panel.position.x else panel.position.x, elbow.y)
	var path := PackedVector2Array([tip, elbow, end])
	draw_rect(panel, Color(0.065, 0.105, 0.098, 0.89))
	draw_polyline(path, Color(0.06, 0.1, 0.09, 0.9), 5.5, true)
	draw_polyline(path, tint, 2.5, true)
	draw_circle(tip, 6, INK, true, -1, true)
	draw_circle(tip, 3.7, tint, true, -1, true)
	draw_rect(Rect2(end - Vector2(3, 3), Vector2(6, 6)), tint)
	var x := panel.position.x + 14.0
	if _key_width > 0:
		draw_rect(Rect2(x, elbow.y + 11, _key_width, 34), tint)
		_text(key_text, x, _key_width, 22, INK)
		x += _key_width + 12
	_text(caption, x, panel.end.x - x - 14, SIZE, LIGHT)


func _text(value: String, x: float, width: float, font_size: int, color: Color) -> void:
	var font := Style.body()
	var baseline := elbow.y + 28 + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, Vector2(x, baseline).round(), value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)
