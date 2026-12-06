extends Node3D

const Session := preload("res://scripts/core/game_session.gd")
const Spec := preload("res://scripts/world/room_spec.gd")
const HUD := preload("res://scripts/player/vitals.gd")
const PulseView := preload("res://scripts/player/pulse_view.gd")
const Encounters := preload("res://tools/p4_a/encounters.gd")

var session := Session.new()
var mode := 0
var title := Label.new()
var instruction := Label.new()
var observation := Label.new()
var last_event := ""
var menu := ColorRect.new()

func _ready() -> void:
	var window := get_window()
	window.title = "NieR:Panda · P4-A 敌人试件"
	window.content_scale_size = Vector2i(1920,1080)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.msaa_3d = Viewport.MSAA_4X
	add_child(session)
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := HUD.new()
	hud.session = session
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.color = Color("#282d29")
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for label in [title,instruction,observation]:
		layer.add_child(label)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_constant_override("outline_size",5)
		label.add_theme_color_override("font_outline_color",Color("#272b26"))
		label.add_theme_font_size_override("font_size",22)
	show_selection()

func show_selection() -> void:
	session.stop()
	mode = 0
	menu.show()
	title.position = Vector2(120,135)
	title.text = "P4-A    敌人验收试件"
	instruction.position = Vector2(120,225)
	instruction.text = "按数字键进入场景\n\n"
	for i in Encounters.TITLES.size():
		instruction.text += "%d    %s\n" % [i+1,Encounters.TITLES[i]]
	observation.position = Vector2(120,655)
	observation.text = "WASD 移动    鼠标瞄准    左键射击    右键净化    空格闪避\n战斗中 R 重开，Esc 返回此页，1–6 直接换组。"

func set_mode(index: int) -> bool:
	if index < 1 or index > 6:
		return false
	session.stop()
	var spec := Spec.new()
	spec.card = &"R4"
	if not session.start(spec,4100+index):
		return false
	if not session.deploy_enemies(Encounters.roster(index),Encounters.protections(index),Encounters.sources(index),2):
		show_selection()
		observation.text = "部署失败，详见引擎日志。"
		return false
	mode = index
	menu.hide()
	title.position = Vector2(24,16)
	instruction.position = Vector2(24,52)
	instruction.text = Encounters.HINTS[index-1]
	observation.position = Vector2(24,88)
	last_event = ""
	session.combat.resolved.connect(PulseView.on_resolved.bind(session.room))
	session.combat.resolved.connect(_observed)
	return true

func _observed(event: Dictionary) -> void:
	var detail := ""
	match event.type:
		"target_hit":
			detail = "%s 命中 %s · %s" % [event.target,event.part,
				"保护拦截" if event.protected else "伤害 %d" % event.amount]
		"target_death": detail = "%s 已击破" % event.target
		"damage": detail = "玩家受伤"
		"graze_reward": detail = "擦弹回能"
		"cancel": detail = "弹丸抵消"
		"pulse": detail = "释放净化"
		_: return
	last_event = "%.2f s   %s" % [event.time,detail]

func _process(_delta: float) -> void:
	if mode == 0:
		return
	var required_live := 0
	for key in session.mission.required:
		if session.combat.targets[key].hp > 0:
			required_live += 1
	var state := {"active":"战斗中","success":"任务完成","failure":"任务失败"}
	title.text = "%d   %s     %s    ·    必要目标 %d    ·    场上弹丸 %d" % [
		mode,Encounters.TITLES[mode-1],state[session.mission.status],required_live,session.combat.shots.size()]
	observation.text = "%s     1–6 换组    R 重开    Esc 返回" % last_event

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: set_mode(event.keycode-KEY_1+1)
		KEY_R:
			if mode != 0: set_mode(mode)
		KEY_ESCAPE: show_selection()
		_: return
	get_viewport().set_input_as_handled()
