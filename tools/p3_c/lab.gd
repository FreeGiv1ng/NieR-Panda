extends "res://scenes/game/main.gd"
## F6-only fixture. All emitted shots and target contacts belong to GameSession.
const SPHERE := preload("res://assets/models/p2_c/sphere.tscn")
const SHIELD := preload("res://assets/models/p2_c/block_shield.tscn")
const PARTS := preload("res://scripts/combat/parts.gd")
const FIXTURE := preload("res://tools/p3_c/fixture_shots.gd")
const TITLES := ["静态黑靶", "Y/N 固定发射器", "穿行及持续接触", "N04-S 部位", "高速、争抢及近墙"]
const INSTRUCTIONS := [
	"向球形黑靶射击。R 重置生命与靶。",
	"橙色 Y 可与白弹抵消，紫色 N 穿过白弹。持续移动躲开。",
	"穿过黑色球体，或留在其中检查保护到期后的再次受伤。",
	"绕行观察锥面、侧面及背面。Q 切换正式规则和历史对照，F 重放接面侧射，G 重放黑体内出生，T 切换移动及转向。",
	"F 重放三组试件：高速穿墙方向、两白争一橙、靠墙出生。观察实际退出。"
]

var mode := 0
const CANDIDATES := ["white", "black", "reject_birth"]
const CANDIDATE_NAMES := ["正式 · 同刻白优先、按实际初始接触", "历史试件 · 同刻黑优先", "历史试件 · 体内拒绝"]
var candidate_index := 0
var moving := false
var next_wave := 0.0
var wave_index := 0
var body: Node3D
var details: Label
var last_result := ""
var exits := 0
var cancel_count := 0
var shots_paid := 0

func _ready() -> void:
	super()
	process_physics_priority = -10
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 16)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(panel)
	details = Label.new()
	details.add_theme_font_size_override("font_size", 20)
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(details)
	_prepare()

func _test_permit(_at: float) -> bool:
	shots_paid += 1
	return true

func _prepare() -> void:
	body = null
	next_wave = 0.5
	wave_index = 0
	shots_paid = 0
	exits = 0
	cancel_count = 0
	last_result = ""
	session.shot_permit = _test_permit
	var world = session.combat
	world.resolved.connect(_observe)
	if mode in [0, 2, 3]:
		body = SHIELD.instantiate() if mode == 3 else SPHERE.instantiate()
		session.room.add_child(body)
		body.position = Vector3(-1, 0, 2 if mode == 2 else -2)
		if mode == 3:
			var shapes: Dictionary = PARTS.read_parts(body, 0.58)
			world.add_parts_target("target", shapes, body.global_transform, 10, CANDIDATES[candidate_index], 0.5, 1)
		else:
			world.add_target("target", body.global_position, 0.59, 10, 1 if mode == 2 else 0)
	get_window().title = "NieR:Panda · P3-C 战斗试件"

func _restart() -> void:
	if session.reset_for_test():
		_prepare()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_5:
		mode = event.keycode - KEY_1
		moving = false
		_restart()
	elif event.keycode == KEY_R:
		_restart()
	elif event.keycode == KEY_Q and mode == 3:
		candidate_index = (candidate_index + 1) % CANDIDATES.size()
		_restart()
	elif event.keycode == KEY_T and mode == 3:
		moving = not moving
	elif event.keycode == KEY_G and mode == 3:
		moving = false
		_restart()
		FIXTURE.player(session.combat, body.position + Vector3(0, 0.58, 0.22), Vector3.RIGHT, session.logic_seconds)
	elif event.keycode == KEY_F and mode in [3, 4]:
		# Both policies get the same pose, trajectory, speed and target HP.
		moving = false
		_restart()
		_diagnostics()
	else:
		return
	get_viewport().set_input_as_handled()

func _diagnostics() -> void:
	var world = session.combat
	var at: float = session.logic_seconds
	if mode == 3:
		FIXTURE.player(world, body.position + Vector3(-2, 0.58, -0.105), Vector3.RIGHT, at)
		return
	FIXTURE.player(world, Vector3(2, 0.58, -4), Vector3.RIGHT, at, 1500.0)
	for i in 2:
		FIXTURE.player(world, Vector3(-3, 0.58, 0), Vector3.RIGHT, at)
	world.spawn_shot("y", Vector3(2, 0.58, 0), Vector3.LEFT, at)
	FIXTURE.player(world, Vector3(10.48, 0.58, 3), Vector3.RIGHT, at)

func _physics_process(delta: float) -> void:
	var at: float = session.logic_seconds
	if session.combat.failed:
		return
	if mode == 1 and at >= next_wave:
		var from := Vector3(-3.0 + (wave_index % 3) * 2.0, 0.58, -5.5)
		var target: Vector3 = session.room.get_node("Cleaner").position
		target.y = from.y
		var line := target - from
		var dir := line.normalized() if line.length_squared() > 0.000001 else Vector3.BACK
		session.combat.spawn_shot("y" if wave_index % 3 != 2 else "n", from, dir, at)
		next_wave = at + 0.48
		wave_index += 1
	if mode == 3 and moving and is_instance_valid(body) and session.combat.targets.has("target"):
		var t := at + delta
		var pose := Transform3D(Basis(Vector3.UP, 0.65 * sin(t)), Vector3(-1 + sin(t * 0.75), 0, -2))
		session.combat.targets.target.next_pose = pose

func _observe(event: Dictionary) -> void:
	match event.type:
		"exit":
			exits += 1
			if mode == 4 or (mode == 3 and event.reason in ["birth_rejected", "part_pending"]):
				last_result = "退出 #%d · %s" % [event.id, event.reason]
		"cancel":
			cancel_count += 1
		"target_hit":
			var label: String = {"white":"白锥拦截", "black":"黑体命中",
				"birth_rejected":"体内出生已拒绝"}.get(event.part, event.part)
			last_result = "%s · 靶剩余 %d HP · t %.5f" % [label, event.hp, event.time]
		"target_death":
			if is_instance_valid(body):
				body.hide()
		"damage", "immune", "death":
			last_result = "%s · t %.5f" % [event.type, event.time]

func _process(_delta: float) -> void:
	if details == null:
		return
	var world = session.combat
	if mode == 3 and is_instance_valid(body) and world.targets.has("target"):
		body.global_transform = world.targets.target.pose
	var policy := ("   %s" % CANDIDATE_NAMES[candidate_index]) if mode == 3 else ""
	var status := "玩家 0 HP · 失败 · R 重来" if world.failed else "玩家 %d HP" % world.hp
	details.text = "%s   %s   %s%s\n%s\nWASD 移动 · 鼠标左键按住射击（共享能量逐发支付） · 1–5 切场 · R 重置\n玩家支付发射 %d   消弹 %d   退出 %d   %s" % [
		mode + 1, TITLES[mode], status, policy, INSTRUCTIONS[mode], shots_paid, cancel_count, exits, last_result]
