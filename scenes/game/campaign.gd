extends "res://scenes/game/main.gd"

const CampaignFlow := preload("res://scripts/levels/p4_b_flow.gd")
const CampaignUI := preload("res://scripts/ui/campaign_ui.gd")
const TransferView := preload("res://scripts/player/transfer_view.gd")
const Desktop := preload("res://scripts/ui/purge_desktop.gd")
const Settings := preload("res://scripts/ui/purge_settings.gd")

const FORMAL_SLOT := "user://campaign/checkpoint"
@export var slot_directory := FORMAL_SLOT
var show_formal_software := false
var settings_profile := "user://purge_settings.cfg"
var flow: CampaignFlow
var ui: CampaignUI
var desktop: Desktop
var settings: Settings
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
	var formal := slot_directory == FORMAL_SLOT or show_formal_software
	if formal:
		flow.configure_campaign()
		settings = Settings.new(get_window(), settings_profile)
	elif not flow.start_campaign(initial_seed):
		push_error("无法建立教学区：" + flow.last_error)
		get_tree().quit(1)
		return
	var vitals := Vitals.new()
	vitals.name = "Vitals"
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.session = session
	vitals.formal = formal
	add_child(vitals)
	vitals.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui = CampaignUI.new()
	ui.name = "RecoveryUI"
	ui.formal = formal
	ui.settings = settings
	add_child(ui)
	ui.setup(flow)
	if formal:
		_mount_desktop()
		flow.resolved.connect(vitals.recovery_feedback)
	else:
		ui.offer_continue()


func _mount_desktop() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	desktop = Desktop.new()
	layer.add_child(desktop)
	desktop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desktop.setup(settings)
	desktop.scan_requested.connect(_begin_scan)
	desktop.continue_requested.connect(_continue_scan)
	desktop.report_requested.connect(_archived_report)
	desktop.completion_retry_requested.connect(_retry_report)
	desktop.report_closed.connect(_open_software)
	desktop.quit_requested.connect(_quit_software)
	ui.software_requested.connect(_open_software)
	ui.report_requested.connect(_show_report)
	get_tree().set_auto_accept_quit(false)
	_open_software()


func _begin_scan(confirmed: bool, skip_tutorial: bool) -> void:
	if flow.new_game(confirmed, skip_tutorial):
		desktop.hide()
		ui.begin_initialization(session.card != &"T1")
	else:
		desktop.error(flow.last_error)


func _continue_scan() -> void:
	if flow.retry():
		desktop.hide()
		ui.open_software()
	else:
		desktop.error(flow.last_error)


func _open_software() -> void:
	flow.leave_campaign()
	ui.open_software()
	desktop.show_menu(flow.slot_info(), flow.tutorial_completed())


func _show_report() -> void:
	desktop.show_report(flow.completion_saved, true)


func _archived_report() -> void:
	var slot := flow.slot_info()
	if slot.state == "completed":
		desktop.show_report(true, false)
	else:
		desktop.show_menu(slot, flow.tutorial_completed())
		desktop.error("完成记录已变化，请检查存档状态。")


func _retry_report() -> void:
	if flow.retry_completion():
		_show_report()
	else:
		desktop.error(flow.last_error)


func _quit_software() -> void:
	if flow.victory_locked and not flow.completion_saved:
		desktop.confirm_leave_report(true)
	else:
		get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(desktop):
		if desktop.visible:
			_quit_software()
		elif session.active():
			ui.request_window_close()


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
		if session.active() and ui.page.is_empty() and flow.interact():
			get_viewport().set_input_as_handled()
