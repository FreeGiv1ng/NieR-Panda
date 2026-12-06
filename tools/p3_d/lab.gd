extends "res://scenes/game/main.gd"

const TARGET := preload("res://assets/models/p2_c/sphere.tscn")
const MODES := ["能量循环", "同刻竞争", "闪避路径", "净化脉冲", "逐弹擦弹", "综合战斗"]
const HELP := [
	"按住左键观察逐发费用，松开后观察回能速率。",
	"同时按空格、右键与左键。持续射击至低能量，再比较费用和拒绝原因。",
	"有方向或原地按空格。沿墙滑行、反向、连续闪避。Q 切换末速对照。",
	"F 放置一圈 Y/N，右键清弹。观察半径内外、空放、冷却及能量。",
	"F 发安全侧掠弹，G 发正面弹，T 放慢速 N。往返穿过同一弹附近观察奖励。",
	"用全部操作对抗固定发射器。靶具备真实生命，玩家可受伤、免伤、失败。"]
const ENDINGS := ["清零再加速", "普通移动速度", "渐进过渡"]
const ACTIONS := {"shot":"射击", "dash":"闪避", "pulse":"净化", "graze":"擦弹"}
const REASONS := {"insufficient":"能量不足", "cooldown":"冷却中", "executing":"闪避执行中", "direction":"无有效方向"}
const H := 0.58

var mode := 0
var ending := 0
var wave := 0
var next_wave := 0.0
var lines: Array[String] = []
var details: Label
var target_model: Node3D
var pulse_exits := 0
var pulse_events := 0

func _ready() -> void:
	super()
	process_physics_priority = -10
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 168)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	details = Label.new()
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_theme_font_size_override("font_size", 20)
	panel.add_child(details)
	prepare()
	get_window().title = "NieR:Panda · P3-D 能力试件"

func prepare() -> void:
	target_model = null
	wave = 0
	next_wave = 0.6
	lines.clear()
	pulse_exits = 0
	pulse_events = 0
	session.room.get_node("Cleaner").dash_end_mode = ending
	session.resources.recorded.connect(resource_event)
	session.combat.resolved.connect(combat_event)
	if mode in [0,5]:
		target_model = TARGET.instantiate()
		session.room.add_child(target_model)
		target_model.position = Vector3(-1.0, 0.0, -2.0)
		session.combat.add_target("lab", target_model.position, 0.59, 15, 1 if mode == 5 else 0)
	if mode == 3:
		send_pulse_ring()
	elif mode == 4:
		send_lane(1.15, 5.0)

func restart() -> void:
	if session.reset_for_test():
		prepare()

func add_line(message: String) -> void:
	lines.push_front(message)
	if lines.size() > 5:
		lines.pop_back()

func resource_event(row: Dictionary) -> void:
	if ACTIONS.has(row.kind):
		var result: String = "成功" if row.accepted else REASONS.get(row.reason, row.reason)
		add_line("%.3f   %s   %s   Δ%.1f   余 %.1f" % [row.time, ACTIONS[row.kind], result, row.actual, row.balance])

func combat_event(row: Dictionary) -> void:
	if row.type == "pulse":
		pulse_events += 1
	elif row.type == "exit" and row.reason == "pulse":
		pulse_exits += 1
	elif row.type in ["damage", "immune", "death"]:
		add_line("%.3f   %s   HP %d" % [row.time, row.type, session.combat.hp])
	elif row.type == "target_death" and is_instance_valid(target_model):
		target_model.hide()

func send_lane(offset: float, speed: float) -> void:
	var center: Vector3 = session.room.get_node("Cleaner").position
	# Choose an inward approach so a wall-adjacent player can still use the fixture.
	var side := 1.0 if center.x < 0 else -1.0
	var start := Vector3(center.x + 3.0 * side, H, center.z + offset)
	session.combat.spawn_shot("n", start, Vector3.LEFT * side, session.logic_seconds, speed, 1, 9.0)

func send_pulse_ring() -> void:
	var center: Vector3 = session.room.get_node("Cleaner").position
	for i in 16:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16)
		var radius := 5.0 if i % 4 == 0 else 3.5
		var start := Vector3(center.x, H, center.z) + dir * radius
		session.combat.spawn_shot("n" if i % 3 == 0 else "y", start, -dir, session.logic_seconds, 0.0, 1, 5.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_6:
		mode = event.keycode - KEY_1
		restart()
	elif event.keycode == KEY_R:
		restart()
	elif event.keycode == KEY_Q and mode == 2:
		ending = (ending + 1) % ENDINGS.size()
		restart()
	elif event.keycode == KEY_F and mode == 3:
		send_pulse_ring()
	elif event.keycode in [KEY_F, KEY_G, KEY_T] and mode == 4:
		send_lane(0 if event.keycode == KEY_G else 1.15, 0.45 if event.keycode == KEY_T else 5.0)
	else:
		return
	get_viewport().set_input_as_handled()

func _physics_process(_delta: float) -> void:
	if not mode in [2,5] or session.combat.failed or session.logic_seconds < next_wave:
		return
	var pos: Vector3 = session.room.get_node("Cleaner").position
	var start := Vector3(-4.0 + (wave % 5) * 2.0, H, -3.0)
	var target := Vector3(pos.x, H, pos.z)
	var dir := (target - start).normalized()
	if dir.length_squared() > 0.5:
		session.combat.spawn_shot("n" if wave % 4 == 0 else "y", start, dir, session.logic_seconds)
		if mode == 5 and wave % 3 == 0:
			send_lane(1.2, 5.0)
	wave += 1
	next_wave = session.logic_seconds + (0.7 if mode == 2 else 0.3)

func _process(_delta: float) -> void:
	if not details:
		return
	var end_text: String = "  末速 · " + ENDINGS[ending] if mode == 2 else ""
	details.text = "%d   %s%s     t %.2f   HP %d   能量 %.1f   脉冲 %d / 清弹 %d\n%s\n1–6 切场 · R 重置 · WASD 移动 · 左键射击 · 空格闪避 · 右键净化\n%s" % [
		mode + 1, MODES[mode], end_text, session.logic_seconds, session.combat.hp, session.resources.energy,
		pulse_events, pulse_exits, HELP[mode], "\n".join(lines)]

