extends "res://scripts/ui/recovery_ui.gd"

var _objective := Label.new()
var _last_hint := ""
var _hint_age := 0.0
var _generation := -1


func setup(controller: RefCounted) -> void:
	super.setup(controller)
	add_child(_objective)
	_objective.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_objective.offset_top = 28.0
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective.add_theme_font_size_override("font_size", 25)
	_objective.add_theme_color_override("font_color", Color("#fffdf0"))
	_objective.add_theme_color_override("font_outline_color", Color("#242925"))
	_objective.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color("#242925"))
	_hint.add_theme_constant_override("outline_size", 6)


func _process(delta: float) -> void:
	super._process(delta)
	if not flow.session.active():
		return
	_objective.visible = page.is_empty()
	if not _objective.visible:
		return
	var message: String = flow.hint()
	if message != _last_hint or _generation != flow.session.generation:
		# Keep the objective below the progress or wave indicator.
		_objective.offset_top = 86.0 if flow.session.card in [&"R3",&"R5",&"R5-S",&"B"] else 28.0
		_last_hint = message
		_generation = flow.session.generation
		_hint_age = 0.0
		_objective.text = message
	_hint_age += delta
	if flow.phase in ["battle", "clear"] and _hint_age > 6.0:
		_objective.hide()


func _pause_page() -> void:
	super._pause_page()
	_body.text += "\n\n" + flow.hint()


func offer_continue() -> void:
	if flow.slot_info().state == "empty" and flow.tutorial_completed() and flow.pause():
		_page("startup", "SCAN ACCESS", "外围教学已完成。可以再次执行教学，或前往系统异常现场。")
		_button("重新体验教学", _new_game.bind(false))
		_button("跳过已完成教学", _new_game.bind(true))
	else:
		super.offer_continue()
