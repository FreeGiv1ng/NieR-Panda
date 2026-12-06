extends Node3D

const RoomSpec := preload("res://scripts/world/room_spec.gd")
const GameSession := preload("res://scripts/core/game_session.gd")
const Vitals := preload("res://scripts/player/vitals.gd")
const PulseView := preload("res://scripts/player/pulse_view.gd")
const Recovery := preload("res://scripts/recovery/run_recovery.gd")
const RecoveryUI := preload("res://scripts/ui/recovery_ui.gd")

@export var initial_room: RoomSpec
@export var initial_seed := 0

@onready var session: GameSession = $Session
var recovery: Recovery


func _enter_tree() -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(1920, 1080)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.msaa_3d = Viewport.MSAA_4X


func _ready() -> void:
	session.lifecycle.connect(_on_session_event)
	recovery = Recovery.new(session)
	var spec := initial_room
	if spec != null and recovery.initial_card(spec.card) != spec.card:
		spec = initial_room.duplicate() as RoomSpec
		spec.card = &"T1"
	if not session.start(spec, initial_seed):
		push_error("Main could not initialize the configured room.")
		get_tree().quit(1)
		return
	var hud := Vitals.new()
	hud.name = "Vitals"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.session = session
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ui := RecoveryUI.new()
	ui.name = "RecoveryUI"
	add_child(ui)
	ui.setup(recovery)
	ui.offer_continue()


func _on_session_event(kind: StringName, _id: int, _generation: int, _sequence: int,
		_step: int, _seconds: float) -> void:
	if kind == &"session_ready":
		session.combat.resolved.connect(PulseView.on_resolved.bind(session.room))
