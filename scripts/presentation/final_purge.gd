extends Control

signal finished
signal network_started

const Frames := preload("res://scripts/world/infection_config.gd")
const Style := preload("res://scripts/ui/purge_style.gd")
const BREAKDOWN := 2.45
const NETWORK := 4.90
const RETURN := 1.0
const RESTORED := Color("#a9d6bb")

var active := false
var elapsed := 0.0
var starts := 0
var completions := 0
var changed: Array = []
var _room: Node3D
var _network_shown := false
var _depths := {}
var _locations := {}
var _parents := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func start(room: Node3D, result: Dictionary) -> void:
	if active:
		return
	_room = room
	changed = result.changed.duplicate()
	_depths = {"B.ROOT":0}
	_locations.clear()
	_parents.clear()
	var layout := [["B.ROOT"]]
	var depth := 0
	while depth < layout.size():
		var next := []
		for id: String in layout[depth]:
			for child: String in Frames.CHILDREN.get(id, []):
				_parents[child] = id
				_depths[child] = depth + 1
				next.append(child)
		if not next.is_empty():
			layout.append(next)
		depth += 1
	var columns := [288, 756, 1208, 1620]
	for tier in layout.size():
		var ids: Array = layout[tier]
		var spacing := minf(64.0, 590.0 / ids.size())
		for row in ids.size():
			_locations[ids[row]] = Vector2(columns[tier], 510 + (row - (ids.size() - 1) * 0.5) * spacing)
	elapsed = 0.0
	_network_shown = false
	active = true
	starts += 1
	show()
	_room.sample_core_breakdown(0.0)


func _process(delta: float) -> void:
	if not active:
		return
	elapsed += delta
	if elapsed >= BREAKDOWN and not _network_shown:
		_network_shown = true
		_room.sample_core_breakdown(1.0)
		network_started.emit()
	if not _network_shown:
		_room.sample_core_breakdown(elapsed / BREAKDOWN)
	if elapsed >= BREAKDOWN + NETWORK + RETURN:
		finish()
	else:
		queue_redraw()


func finish() -> void:
	if not active:
		return
	if is_instance_valid(_room):
		_room.sample_core_breakdown(1.0)
	active = false
	hide()
	_room = null
	completions += 1
	finished.emit()


func clear() -> void:
	active = false
	_room = null
	hide()


func _draw() -> void:
	if not active:
		return
	var mono := Style.mono()
	var body := Style.body()
	var bounds := Rect2(Vector2.ZERO, size)
	if elapsed < BREAKDOWN:
		draw_rect(Rect2(0, 900, 1920, 180), Color(0.06, 0.10, 0.09, 0.76))
		draw_string(mono, Vector2(76, 975), "FINAL PURGE   /   ROOT CORE OFFLINE",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 39, Style.LIGHT)
	else:
		var seconds := elapsed - BREAKDOWN
		draw_rect(bounds, Color("#17231f"))
		draw_rect(Rect2(64, 146, 1792, 722), Color("#2b3932"))
		draw_line(Vector2(64, 148), Vector2(1856, 148), RESTORED, 3)
		draw_string(mono, Vector2(64, 105), "FINAL PURGE   /   INFECTION NETWORK",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Style.LIGHT)
		for id: String in _parents:
			var parent: String = _parents[id]
			var from: Vector2 = _locations[parent] + Vector2(109, 0)
			var to: Vector2 = _locations[id] - Vector2(109, 0)
			var flag := _node_progress(id, seconds)
			draw_line(from, to, Color("#63776e"), 1.5, true)
			if id in changed and flag > 0.0:
				draw_line(from, from.lerp(to, flag), RESTORED, 3.0, true)
		for id: String in _locations:
			var point: Vector2 = _locations[id]
			var progress := _node_progress(id, seconds)
			var color := Color("#9f614f").lerp(RESTORED, progress) if id in changed else Color("#a3af9c")
			var box := Rect2(point - Vector2(109, 16), Vector2(218, 32))
			draw_rect(box, Color("#16241e"))
			draw_rect(box, color, false, 2.0)
			draw_string(mono, point + Vector2(-100, 7), id, HORIZONTAL_ALIGNMENT_CENTER, 200, 23, color)
		var status := "正在逐级确认净化结果" if seconds < NETWORK else "SYSTEM RESTORED   /   正在返回查杀报告"
		draw_string(body, Vector2(76, 975), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, RESTORED)
		if seconds > NETWORK:
			draw_rect(bounds, Color(0.05, 0.10, 0.08, 0.65 * smoothstep(NETWORK, NETWORK + RETURN, seconds)))
	draw_string(body, Vector2(1560, 975), "Esc   跳过演出", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Style.LIGHT)


func _node_progress(id: String, seconds: float) -> float:
	var begins: float = 0.18 + _depths[id] * 1.15
	return smoothstep(begins, begins + 0.85, seconds)
