extends "res://scenes/game/main.gd"

const CARDS := [ &"T1", &"R1", &"R3", &"B" ]
const SIZES := ["S", "M", "L", "XL"]


func _ready() -> void:
	super()
	_set_title(1)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F11:
		var window := get_window()
		window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
		var index: int = event.keycode - KEY_1
		var spec := RoomSpec.new()
		spec.card = CARDS[index]
		session.stop()
		if not session.start(spec, initial_seed):
			push_error("Cannot start review room %s" % spec.card)
			return
		_set_title(index)
	else:
		return
	get_viewport().set_input_as_handled()


func _set_title(index: int) -> void:
	get_window().title = "P3-B · %s / %s · 1–4 S/M/L/XL · F11 全屏" % [SIZES[index], CARDS[index]]
