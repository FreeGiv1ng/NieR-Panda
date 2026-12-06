extends Node3D

const RoomSpec := preload("res://scripts/world/room_spec.gd")
const GameSession := preload("res://scripts/core/game_session.gd")

@export var initial_room: RoomSpec
@export var initial_seed := 0

@onready var session: GameSession = $Session


func _enter_tree() -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(1920, 1080)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.msaa_3d = Viewport.MSAA_4X


func _ready() -> void:
	if not session.start(initial_room, initial_seed):
		push_error("Main could not initialize the configured room.")
		get_tree().quit(1)
