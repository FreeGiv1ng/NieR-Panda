extends "res://scenes/visual_tests/p2_b/inspection.gd"

const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
const LAYOUTS := ["Overview", "Near wall", "Corners and edges", "Motion · 1x"]

@onready var exhibits = $Stage/Exhibits
var room_index := 1
var reference := false
var layout_index := 0
var region_offset := 0
var yaw_step := 0
var motion_time := 0.0
var motion_playing := false


func _ready() -> void:
	super._ready()
	select_layout(0)


func select_room(index: int, reference_angle: bool = false) -> void:
	if index != room_index:
		var previous: Node3D = room
		stage.remove_child(previous)
		previous.queue_free()
		room = Profiles.create(index)
		room.name = "Room"
		stage.add_child(room)
		room_index = index
	reference = reference_angle
	Profiles.apply_camera(room, reference)
	room.set_gates_open(gates_open)
	room.set_diagnostics(diagnostics)
	select_layout(layout_index)


func select_layout(index: int) -> void:
	layout_index = index
	exhibits.arrange(Profiles.SIZES[room_index], layout_index, region_offset, yaw_step * 45.0)
	motion_playing = index == 3
	motion_time = 0.0
	if motion_playing:
		exhibits.set_motion_time(0.0)
	var dims: Vector2i = Profiles.SIZES[room_index]
	var angle := "60° reference" if reference else "68°"
	var mode: String = LAYOUTS[layout_index]
	if layout_index == 2:
		# Name the region occupied by CLEANER; the remaining models advance with it.
		mode += " / " + exhibits.REGIONS[region_offset]
	var title := "%s  %d × %d    %s    %s    +%d°" % [
		Profiles.NAMES[room_index], dims.x, dims.y, angle, mode, yaw_step * 45]
	if layout_index in [1, 2]:
		title += "    CLEANER %.2f" % exhibits.cleaner_inset
	get_window().title = "NieR:Panda | P2-E.1 | " + title
	$Controls.text = title + "\n1–4  Room     Tab  Layout     ← →  Position     R  Rotate     A  Angle     I  Inset     V  Entities     Space  Pause     F1  Help"


func _process(delta: float) -> void:
	if motion_playing:
		motion_time = fposmod(motion_time + delta, exhibits.MOTION_PERIOD)
		exhibits.set_motion_time(motion_time)


func _input(event: InputEvent) -> void:
	super._input(event)
	if not is_node_ready() or not focused:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			select_room(event.keycode - KEY_1)
		KEY_TAB:
			select_layout((layout_index + 1) % LAYOUTS.size())
		KEY_LEFT, KEY_RIGHT:
			var step := 1 if event.keycode == KEY_RIGHT else -1
			region_offset = posmod(region_offset + step, exhibits.REGIONS.size())
			select_layout(2)
		KEY_R:
			yaw_step = (yaw_step + 1) % 8
			select_layout(layout_index)
		KEY_A:
			select_room(room_index, not reference)
		KEY_I:
			var insets := [0.43, 0.55, 0.70]
			exhibits.cleaner_inset = insets[(insets.find(exhibits.cleaner_inset) + 1) % insets.size()]
			select_layout(layout_index)
		KEY_V:
			exhibits.visible = not exhibits.visible
		KEY_SPACE:
			if layout_index == 3:
				motion_playing = not motion_playing
		KEY_F1:
			$Controls.visible = not $Controls.visible
