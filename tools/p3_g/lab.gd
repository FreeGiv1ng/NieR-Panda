extends Node3D

signal mode_changed

const Session := preload("res://scripts/core/game_session.gd")
const Space := preload("res://scripts/recovery/recovery_space.gd")
const Grid := preload("res://scripts/world/infection_world.gd")
const HUD := preload("res://scripts/player/vitals.gd")
const PulseView := preload("res://scripts/player/pulse_view.gd")
const Shield := preload("res://assets/models/p2_c/block_shield.tscn")
const Sphere := preload("res://assets/models/p2_c/sphere.tscn")
const Parts := preload("res://scripts/combat/parts.gd")
const CoreBody := preload("res://scripts/world/core_body.gd")
const FLab := preload("res://tools/p3_f/lab.tscn")
const TITLES := ["战斗与抵消","感染任务","供能与守护","修复与回滚","CORE 后方空间","混合压力"]
const CARDS := ["R1","R1","R5","STORY","B","R3"]
const GROUND := ["R1","R2","R3"]
const CLUES := [
	"绕过黑球与旋转盾，观察锥面拦截、背后命中、消弹与擦弹。",
	"R1 净化 A、B 并击破靶；R2 尝试边走边净化；R3 清理回染网络。达标按 V 进入下一房。",
	"守住 30 秒。蓝区内实际供能。Q 重置对照 D05 阻挡。K 发一枚额外守护弹。",
	"按下方指引连续跨房。检查点 E，暂停 Esc，V 进入下一空间。",
	"从南侧绕至后方，留意玩家和敌弹的可见性。Q 换半径并重置，右键净化可穿过本体。",
	"旋转盾与混合弹幕。Q 切换 R3 感染网络／R5 守护供能与混合地面。"
]

var session: Session
var mode := 1
var segment := 0
var blocking := false
var core_radius := CoreBody.RECOMMENDED_RADIUS
var active_targets := {}
var relief := Label.new()
var recovery_lab: Node
var lab_root := "user://p3_g_lab/slot"
var ui:
	get: return recovery_lab.ui if is_instance_valid(recovery_lab) else null
var flow:
	get: return recovery_lab.flow if is_instance_valid(recovery_lab) else null
var _stage: Node3D
var _next_burst := 0.0
var _wave := 0
var _event := ""
var _load
var core: Node3D

func _ready() -> void:
	var w := get_window()
	w.content_scale_size = Vector2i(1920,1080)
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	w.msaa_3d = Viewport.MSAA_4X
	process_physics_priority = -12
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	relief.position = Vector2(24,18)
	relief.add_theme_font_size_override("font_size", 21)
	relief.add_theme_constant_override("outline_size",5)
	relief.add_theme_color_override("font_outline_color",Color("242b2a"))
	layer.add_child(relief)
	set_mode(mode)

func current_room() -> String:
	return str(session.card)

func set_mode(index: int, room_index := 0) -> void:
	if index < 1 or index > 6 or room_index < 0 or room_index >= GROUND.size():
		return
	_load = null
	active_targets.clear()
	core = null
	recovery_lab = null
	session = null
	if is_instance_valid(_stage):
		_stage.free()
	_stage = Node3D.new()
	add_child(_stage)
	mode = index
	segment = room_index
	_event = ""
	if mode == 4:
		recovery_lab = FLab.instantiate()
		recovery_lab.lab_root = lab_root
		_stage.add_child(recovery_lab)
		recovery_lab.details.position.y = 116
		session = recovery_lab.session
	else:
		session = Session.new()
		_stage.add_child(session)
		session.lifecycle.connect(_ready_room)
		var spec := Space.new()
		spec.card = GROUND[segment] if mode == 2 else CARDS[mode-1]
		if mode == 6 and segment == 1:
			spec.card = &"R5"
			# Isolated mixed-load layout. Keep the real guardian and supply
			# rectangle and add two declared grid templates over their approach.
			var trial_grid := Grid.new()
			var regions := Grid.Config.REGIONS.duplicate()
			regions.append(["R5.MIX_DAMAGE",Vector2i(4,4),5,Grid.DAMAGE])
			regions.append(["R5.MIX_INERTIA",Vector2i(4,4),13,Grid.INERTIA])
			if not trial_grid.configure(regions,Grid.Config.CHILDREN):
				push_error(trial_grid.configuration_error)
				return
			session.start(spec,3858,trial_grid)
		else:
			session.start(spec,3858)
		var hud := HUD.new()
		hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.session = session
		_stage.add_child(hud)
		hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().title = "NieR:Panda · P3-G 综合试件"
	mode_changed.emit()

func _ready_room(kind: StringName, _id: int, _gen: int, _seq: int, _step: int, _at: float) -> void:
	if kind != &"session_ready":
		return
	active_targets.clear()
	_next_burst = 0.7
	_wave = 0
	session.combat.resolved.connect(PulseView.on_resolved.bind(session.room))
	session.combat.resolved.connect(_observed)
	if mode == 1:
		_target("black",Vector3(-3,0,2),false)
		_target("shield",Vector3(2,0,-2),true)
	elif mode == 2:
		_target("object",Vector3(0,0,-2),false)
		session.mission.enroll("object",session.combat.targets)
		session.mission.seal_roster()
	elif mode == 3:
		session.infection_view.set_guard_blocking(blocking)
	elif mode == 5:
		core = CoreBody.spawn(session.room,core_radius)
		session.resources.energy = 32.0
	elif mode == 6:
		_setup_load()

func _target(key: String, point: Vector3, shield: bool) -> void:
	var mesh: Node3D = Shield.instantiate() if shield else Sphere.instantiate()
	session.room.add_child(mesh)
	mesh.position = point
	active_targets[key] = mesh
	if shield:
		session.combat.add_parts_target(key,Parts.read_parts(mesh),mesh.global_transform,8,"white",0.50,1)
	else:
		session.combat.add_target(key,point,0.59,3,1)

func _observed(e: Dictionary) -> void:
	if e.type == "target_death" and active_targets.has(e.target):
		active_targets[e.target].hide()
	if e.type in ["cancel","damage","death","graze_reward","target_hit","pulse","node_hit","room_terminal","mission_terminal"]:
		_event = "%s  %.3f s" % [e.type,e.time]
		if e.type == "target_hit":
			_event += "  " + str(e.part)

func _ground_next() -> void:
	if segment >= 2 or not session.mission.gate_open():
		return
	segment += 1
	var spec := Space.new()
	spec.card = GROUND[segment]
	var cooldown := maxf(0,session.resources.pulse_ready-session.logic_seconds)
	var regen_delay := maxf(0,session.resources.fast_after-session.logic_seconds)
	session.replace_room(spec,session.initial_seed,session.grid,session.combat.hp,session.combat.max_hp,
			session.resources.energy,spec.start_position())
	session.resources.pulse_ready = cooldown
	session.resources.fast_after = regen_delay

func _shoot(origin: Vector3, destination: Vector3, kind: String, guard := false) -> void:
	origin.y = 0.58
	destination.y = origin.y
	session.combat.spawn_shot(kind,origin,origin.direction_to(destination),session.logic_seconds,5.0,1,5.0,true,guard,"guardian" if guard else "player")

func _physics_process(delta: float) -> void:
	if mode == 4 or session == null or session.suspended or session.combat.failed or session.mission.status != "active":
		return
	var now := session.logic_seconds
	if mode == 6:
		_step_load(delta)
		return
	if mode == 1 and active_targets.shield.visible:
		var t := now+delta
		session.combat.targets.shield.next_pose = Transform3D(Basis(Vector3.UP,0.85*t),Vector3(2+0.7*sin(t),0,-2))
	if mode not in [1,3,5] or now < _next_burst:
		return
	var player: Vector3 = session.room.get_node("Cleaner").position
	if mode == 3:
		_shoot(Vector3((-2 if _wave%2 else 2),0,-4),Vector3(0,0,4),"y",true)
		_next_burst = now+3.75
	else:
		var from := Vector3(3 if _wave%2 else -3,0,-5 if mode==1 else -7)
		_shoot(from, player + Vector3.RIGHT * (0.9 if _wave%3==1 else 0.0),"n" if _wave%3==2 else "y")
		_next_burst = now + (0.82 if mode==1 else 1.0)
	_wave += 1

func _process(_delta: float) -> void:
	if session == null:
		return
	if mode == 1 and active_targets.has("shield") and session.combat.targets.has("shield"):
		active_targets.shield.global_transform = session.combat.targets.shield.pose
	var state := session.mission.status
	if mode == 3:
		state = ("B 阻挡候选" if blocking else "A 非阻挡候选") + "  ·  " + state
	elif mode == 5:
		state = "移动半径 %.2f 格" % core_radius
	relief.text = "G%d  %s    %s  ·  %s    1–6 切换    R 重置当前独立试件\n%s\n%s" % [
		mode,TITLES[mode-1],session.card,state,CLUES[mode-1],_event]
	if mode == 4:
		relief.text = "G4  修复与回滚    1–6 切换    WASD 移动 · 左键射击 · 右键净化 · 空格闪避"

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if mode == 4 and not recovery_lab.ui.page.is_empty():
		return
	match event.keycode:
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
			if mode != event.keycode - KEY_1 + 1:
				set_mode(event.keycode - KEY_1 + 1)
		KEY_R:
			if mode != 4:
				set_mode(mode,segment)
		KEY_V:
			if mode == 2: _ground_next()
		KEY_Q:
			if mode == 3:
				blocking = not blocking
				set_mode(3)
			elif mode == 5:
				core_radius = 1.20 if core_radius == CoreBody.RECOMMENDED_RADIUS else CoreBody.RECOMMENDED_RADIUS
				set_mode(5)
			elif mode == 6:
				set_mode(6,1-segment)
		KEY_K:
			if mode == 3:
				_shoot(Vector3(0,0,-4),Vector3(0,0,4),"y",true)
		_: return
	get_viewport().set_input_as_handled()
func _setup_load() -> void:
	_load = preload("res://tools/p3_g/bench_load.gd").new()
	_load.configure(session,1)

func _step_load(_delta: float) -> void:
	_load.step()
