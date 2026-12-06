extends Node3D

const Session := preload("res://scripts/core/game_session.gd")
const Flow := preload("res://scripts/recovery/run_recovery.gd")
const Space := preload("res://scripts/recovery/recovery_space.gd")
const Store := preload("res://scripts/recovery/checkpoint_store.gd")
const UI := preload("res://scripts/ui/recovery_ui.gd")
const Vitals := preload("res://scripts/player/vitals.gd")
const PulseView := preload("res://scripts/player/pulse_view.gd")

class LabStore extends Store:
	var obstruct_once := false

	func _at_boundary(phase: String, path: String) -> void:
		if obstruct_once and phase == "create":
			obstruct_once = false
			DirAccess.make_dir_absolute(path)

const ROUTE := ["T1","T2","STORY","R1","LINK-02","R2","LINK-03","R3","REST","R4",
	"LINK-04","R5","LINK-05","R6","ACCESS","B"]
const HELP := {
	"STORY":"到中央检查点按 E，记录成功后 V 进入 R1。",
	"R1":"右键净化 A 和 B 文件。靠近北墙还能提前净化墙外 H-01。",
	"LINK-02":"左侧 H-01 满血保留。J 发出一枚受控敌弹，再走近领取。",
	"REST":"右键净化左侧 F，然后靠近右侧晶体。北面 CP-02 可在领取前后分别记录。",
	"R3":"净化至少四个区域，或先净化源 S 阻止回染。",
	"R5":"存活 30 秒。K 向节点发一枚守护弹，命中六次可触发节点失败。J 发出一枚定向玩家弹。",
	"LINK-05":"沿窄道北行，E 可确认或跳过 CP-03。",
	"ACCESS":"中央 CP-BOSS 主动建档，重试将回到战前。",
	"B":"此处为整战重建试件。J 可受击；Esc 载入战前记录。"
}

var session := Session.new()
var flow: Flow
var ui := UI.new()
var details := Label.new()
var note := ""
# Test-only scene. Override only by a parent probe before adding to the tree.
var lab_root := "user://p3_f_lab/slot"

func _ready() -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(1920, 1080)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.msaa_3d = Viewport.MSAA_4X
	window.title = "NieR:Panda · P3-F 恢复试件"
	add_child(session)
	session.lifecycle.connect(_on_session)
	var spec := Space.new()
	spec.card = "STORY"
	session.start(spec, 0)
	flow = Flow.new(session, lab_root)
	flow.store = LabStore.new(lab_root)
	flow.acknowledge_story()
	var hud := Vitals.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.session = session
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(details)
	details.position = Vector2(24,80)
	details.add_theme_font_size_override("font_size", 21)
	details.add_theme_constant_override("outline_size", 4)
	details.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(ui)
	ui.setup(flow)
	ui.offer_continue()

func _on_session(kind: StringName, _id: int, _generation: int, _seq: int, _step: int, _time: float) -> void:
	if kind != &"session_ready":
		return
	session.combat.resolved.connect(PulseView.on_resolved.bind(session.room))
	if flow != null and session.card == &"STORY":
		flow.acknowledge_story()
	# Empty authored enemy roster in this isolated route. Real files, guard
	# deadline, resource payments and room terminal still arbitrate success.
	if session.card in [&"T1",&"T2",&"R1",&"R2",&"R3",&"R4",&"R6"]:
		session.mission.seal_roster()

func advance() -> bool:
	var i := ROUTE.find(str(session.card))
	if i < 0 or i + 1 >= ROUTE.size():
		note = "已抵达试件终点"
		return false
	if session.card in [&"T1",&"T2",&"R1",&"R2",&"R3",&"R4",&"R5",&"R6"] and not session.mission.gate_open():
		note = "先完成本房任务"
		return false
	if not flow.transition(ROUTE[i + 1]):
		note = "门禁未开放  ·  " + flow.last_error
		return false
	if session.card == &"STORY":
		flow.acknowledge_story()
	note = ""
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if flow == null or not ui.page.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_V: advance()
		KEY_J, KEY_K:
			var is_node: bool = event.keycode == KEY_K
			if is_node and session.card != &"R5":
				return
			var target: Vector3 = Vector3(0,0.58,4) if is_node else session.room.get_node("Cleaner").position + Vector3.UP * 0.58
			session.combat.spawn_shot("n",target + Vector3.FORWARD * 1.0, Vector3.BACK,session.logic_seconds,
					3.0, 1, 2.0,true,is_node,"guardian" if is_node else "player")
		KEY_Y:
			flow.store.obstruct_once = true
			note = "已安排一次候选文件创建失败，确认后可重试"
		_: return
	get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if flow == null or not session.active():
		return
	details.text = "%s  ·  %s    H-01 %s    F %s\n%s\nV 下一空间   J 玩家弹   K 守护弹   Y 下次写入故障   Esc 暂停／载入\n%s" % [
		session.card,session.mission.status,session.grid.function_state("H-01"),session.grid.function_state("Capacity"),
		HELP.get(str(session.card),"完成当前前置，V 前往下一空间。"),note]
