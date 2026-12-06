extends SceneTree

const ROOM = preload("res://scenes/visual_tests/p2_b/inspection.tscn")
var room


func _initialize() -> void:
	start.call_deferred()


func start() -> void:
	room = ROOM.instantiate()
	root.add_child(room)
	root.window_input.connect(handle_window_input)


func handle_window_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F11:
				root.mode = Window.MODE_WINDOWED if root.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			KEY_1, KEY_2, KEY_3:
				root.mode = Window.MODE_WINDOWED
				var sizes := [Vector2i(1920,1080), Vector2i(1721,721), Vector2i(960,720)]
				root.size = sizes[event.keycode - KEY_1]
