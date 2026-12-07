extends "res://scenes/game/main.gd"

const CampaignFlow := preload("res://scripts/levels/p4_b_flow.gd")
const CampaignUI := preload("res://scripts/ui/campaign_ui.gd")
const TransferView := preload("res://scripts/player/transfer_view.gd")

@export var slot_directory := "user://campaign/checkpoint"
var flow: CampaignFlow
var ui: CampaignUI
var _transfer: TransferView


func _ready() -> void:
	# Sample after GameSession has finished the fixed step, including combat and motion.
	process_physics_priority = 10
	session.lifecycle.connect(_on_session_event)
	flow = CampaignFlow.new(session, slot_directory)
	var trial := OS.get_cmdline_user_args()
	flow.guard_blocking = not trial.has("--r5-pass-through")
	flow.guard_node_first = trial.has("--r5-node-first")
	flow.r6_expanded = not trial.has("--r6-three")
	recovery = flow
	if not flow.start_campaign(initial_seed):
		push_error("无法建立教学区：" + flow.last_error)
		get_tree().quit(1)
		return
	var vitals := Vitals.new()
	vitals.name = "Vitals"
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.session = session
	add_child(vitals)
	vitals.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui = CampaignUI.new()
	ui.name = "RecoveryUI"
	add_child(ui)
	ui.setup(flow)
	ui.offer_continue()


func _physics_process(delta: float) -> void:
	if flow == null or not session.active():
		return
	flow.advance(delta)
	ui.present_victory()
	if session.room.sector == "CORE":
		session.room.sync_boss(session)
	# The retry action becomes available on the same committed physics step
	# even when two physics ticks share a rendered frame.
	if session.mission.status == "failure":
		ui.present_failure()
	if flow.phase in ["extract", "reconstruct"]:
		if not is_instance_valid(_transfer):
			_transfer = TransferView.new()
			var cleaner := session.room.get_node("Cleaner") as Node3D
			cleaner.add_child(_transfer)
			_transfer.begin(cleaner, flow.phase)
		_transfer.sample(flow.transfer_progress())
	elif is_instance_valid(_transfer):
		_transfer.finish()
		_transfer.free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if ui.page.is_empty() and flow.interact():
			get_viewport().set_input_as_handled()
