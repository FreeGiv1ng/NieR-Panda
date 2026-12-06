extends "res://scenes/game/main.gd"

const TARGET := preload("res://assets/models/p2_c/sphere.tscn")
const CARDS := ["R1", "R2", "R3", "R3", "R5", "R5"]
const TITLES := ["文件与递归", "危险地面", "感染网络", "D04 同刻对照", "节点守护", "D05 路径 / 跨房"]
const CLUES := [
	"击破黑靶并净化三份文件。B 可递归解除 C。",
	"左侧伤害，右侧惯性。黑靶击破后两区都可安全清理。",
	"击破黑靶，令五区至少四区完整净化。源 S 在 (0,−5)。",
	"F 在当前位置发起一次付费净化并对齐传播。Q 换顺序并重置。",
	"守住 30 秒。可拦截来弹，F 追加一枚节点攻击弹。",
	"Q 对照同一路径的节点阻挡。V 切至跨房试件或返回。"]

var mode := 0
var d04 := "A"
var blocking := false
var cross_room := false
var paired_input := false
var release_replay := false
var next_attack := 1.0
var details: Label
var target_model: Node3D
var notes: Array[String] = []

func _ready() -> void:
	super()
	process_physics_priority = -10
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 76)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	details = Label.new()
	details.add_theme_font_size_override("font_size", 18)
	panel.add_child(details)
	get_window().title = "NieR:Panda · P3-E 任务试件"
	restart()

func restart(preserve_world := false) -> void:
	target_model = null
	notes.clear()
	paired_input = false
	release_replay = false
	var carried := session.grid if preserve_world else null
	session.stop()
	var spec := RoomSpec.new()
	spec.card = "R1" if mode == 5 and cross_room else CARDS[mode]
	session.start(spec, initial_seed, carried)
	var player := session.room.get_node("Cleaner") as CharacterBody3D
	if mode <= 2:
		var spot := Vector3(0, 0, -1)
		target_model = TARGET.instantiate()
		session.room.add_child(target_model)
		target_model.position = spot
		session.combat.add_target("lab_target", spot, 0.60, 2)
		session.mission.enroll("lab_target", session.combat.targets)
		session.mission.seal_roster()
	if mode == 3:
		player.position = Vector3(-7, 0, -5)
		session.mission.d04 = d04
	elif mode == 5:
		if cross_room:
			player.position = Vector3(-3, 0, -7.5)
		else:
			player.position = Vector3(-3, 0, 4)
			session.infection_view.set_guard_blocking(blocking)
	next_attack = 1.0
	session.combat.resolved.connect(_observe)

func _observe(event: Dictionary) -> void:
	if event.type == "target_death" and is_instance_valid(target_model):
		target_model.hide()
	if event.type in ["pulse", "damage", "death", "node_hit", "mission_terminal", "reinfection", "infection_pulse"]:
		notes.push_front("%.4f  %s" % [event.time, event.type])
		if notes.size() > 3:
			notes.pop_back()

func _attack() -> void:
	session.combat.spawn_shot("y", Vector3(0, 0.58, -5), Vector3.BACK,
			session.logic_seconds, 4, 1, 5, true, true, "guardian")

func _physics_process(_delta: float) -> void:
	var player := session.room.get_node("Cleaner") as CleanerType
	if release_replay:
		player.set_replay_enabled(false)
		release_replay = false
	if paired_input:
		session.mission.next_spread = session.logic_seconds
		player.set_replay_enabled(true)
		player.set_replay_input(Vector2.ZERO, Vector2(1250, 420), true, false, false, true)
		paired_input = false
		release_replay = true
	if (mode == 4 or (mode == 5 and not cross_room)) and session.mission.status == "active" and session.logic_seconds >= next_attack:
		_attack()
		next_attack += 4.0

const CleanerType := preload("res://scripts/player/cleaner.gd")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_6:
		mode = event.keycode - KEY_1
		cross_room = false
		restart()
	elif event.keycode == KEY_R:
		restart()
	elif event.keycode == KEY_Q and mode == 3:
		d04 = "B" if d04 == "A" else "A"
		restart()
	elif event.keycode == KEY_Q and mode == 5 and not cross_room:
		blocking = not blocking
		restart()
	elif event.keycode == KEY_V and mode == 5:
		cross_room = not cross_room
		restart()
	elif event.keycode == KEY_G and mode == 5 and cross_room:
		restart(true)
	elif event.keycode == KEY_F and mode == 3:
		paired_input = true
	elif event.keycode == KEY_F and mode == 4:
		_attack()
	else:
		return
	get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if details == null:
		return
	var extra := ""
	if mode == 3:
		extra = "候选 %s · A %d 格 · C %d 格" % [d04, session.grid.remaining("R3.A").size(), session.grid.remaining("R3.C").size()]
	elif mode == 5:
		extra = "B · 阻挡" if blocking else "A · 不阻挡"
		if cross_room:
			extra = "隔墙右键净化，G 重建本房 · H-01 %s" % session.grid.function_state("H-01")
	var states := {"active":"进行中", "success":"成功", "failure":"失败"}
	details.text = "%d  %s    %s    %s\n%s\n1–6 切场 · R 重置 · WASD 移动 · 左键射击 · 空格闪避 · 右键净化\n%s" % [
		mode+1, TITLES[mode], states.get(session.mission.status, ""), extra, CLUES[mode], "   ".join(notes)]
