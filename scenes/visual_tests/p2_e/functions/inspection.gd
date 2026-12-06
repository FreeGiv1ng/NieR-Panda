extends "res://scenes/visual_tests/p2_b/inspection.gd"

const Layout := preload("res://scenes/visual_tests/p2_e/functions/layout.gd")
const Entity := preload("res://assets/functions/entity.gd")
const Events := preload("res://scenes/visual_tests/p2_e/functions/events.gd")
const Cleaner := preload("res://assets/models/p2_c/cleaner.tscn")
const Cylinder := preload("res://assets/models/p2_c/cylinder.tscn")
const Orb := preload("res://assets/models/p2_c/sphere.tscn")
const Boss := preload("res://assets/boss/panda_core.tscn")
const EXHIBITS := ["gallery", "r1", "repair", "checkpoint", "rest", "r5", "core", "transport", "occlusion"]
const TITLES := ["六类模型 · 同一尺度", "R1 · 文件净化", "LINK-02 · 普通修复", "LINK-05 · 紧凑检查点",
	"中段休整区 · F 与容量扩展", "R5 · 守护与供能", "CORE ACCESS · 抵达与准备", "单向传输 · 双端试件",
	"XL · 近墙与 Boss 遮挡诊断"]

var exhibit := "gallery"
var entities := {}
var logical_centers := {}
var cleaner: Node3D
var occluder: Node3D
var events
var variant := 0
var duration := 0.0
var clip_time := 0.0
var playing := false

func _ready() -> void:
	super._ready()
	select_exhibit("gallery")

func select_exhibit(key: String) -> void:
	if not EXHIBITS.has(key):
		return
	playing = false
	exhibit = key
	variant = 0
	clip_time = 0
	events = null
	occluder = null
	entities.clear()
	room.free()
	room = Layout.make_room(key)
	room.name = "Room"
	stage.add_child(room)
	# Open thresholds in safe samples; battle references keep their archived gates.
	room.set_gates_open(key in ["rest", "transport"])
	logical_centers = Layout.centers(key)
	for id: String in logical_centers:
		var entity := Entity.new()
		var pos: Vector2 = logical_centers[id]
		entity.name = id.replace(".", "_")
		entity.position = Vector3(pos.x, 0, pos.y)
		if key == "checkpoint":
			entity.position = Layout.Hall.CP03_MOUNT
		var kind: String = "file" if key == "occlusion" else Layout.CATALOG[id][0]
		room.add_child(entity)
		entity.configure(kind, key == "checkpoint")
		entities[id] = entity
	var origin: Vector2 = Layout.PLAYER_START[key]
	cleaner = _actor(Cleaner, origin, "CLEANER")
	match key:
		"r1": _actor(Cylinder, Vector2(0,-1), "N02")
		"r5":
			_actor(Orb, Vector2(0,-6), "N01")
			_actor(Cylinder, Vector2(7,-5), "N02")
		"occlusion":
			occluder = _actor(Boss, Vector2(0,-2), "Boss")
			for entity in entities.values():
				entity.set_state("restored")
	if key == "occlusion":
		duration = 0
	else:
		events = Events.new()
		events.name = "Events"
		room.add_child(events)
		events.configure(self)
		duration = events.duration
	sample_at(0)
	_update_label()

func _actor(scene: PackedScene, pos: Vector2, id: String) -> Node3D:
	var actor: Node3D = scene.instantiate()
	actor.position = Vector3(pos.x,0,pos.y)
	actor.name = id
	room.add_child(actor)
	return actor

func select_variant(index: int) -> void:
	if events != null and not events.cue_times.is_empty():
		variant = posmod(index, events.cue_times.size())
		playing = false
		sample_at(events.cue_times[variant])

func sample_at(seconds: float) -> void:
	clip_time = clampf(seconds, 0.0, duration)
	if events != null:
		events.sample_at(clip_time)
		var next_variant := 0
		for i in events.cue_times.size():
			if float(events.cue_times[i]) <= clip_time:
				next_variant = i
		variant = next_variant
	else:
		for entity in entities.values():
			entity.sample(clip_time)
	_update_label()

func set_playing(value: bool) -> void:
	playing = value and duration > 0
	_update_label()

func _process(delta: float) -> void:
	if playing:
		sample_at(clip_time + delta)
		if clip_time >= duration:
			set_playing(false)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		super._input(event)
		return
	if not is_node_ready() or not focused or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			select_exhibit(EXHIBITS[event.keycode - KEY_1])
		KEY_LEFT, KEY_RIGHT:
			select_variant(variant + (1 if event.keycode == KEY_RIGHT else -1))
		KEY_SPACE:
			if not playing and clip_time >= duration:
				sample_at(0)
			set_playing(not playing)
		KEY_R, KEY_ESCAPE:
			sample_at(0)
			set_playing(event.keycode == KEY_R)
		KEY_F1:
			$Controls.visible = not $Controls.visible

func _update_label() -> void:
	var cue := "诊断样位"
	if events != null and not events.cue_labels.is_empty():
		cue = events.cue_labels[variant]
	var title: String = TITLES[EXHIBITS.find(exhibit)] + "  /  " + cue
	var label_text := title
	if duration > 0:
		label_text += "   %.1f / %.1f s   %s" % [clip_time, duration, "播放中" if playing else "暂停"]
	label_text += "\n1 陈列   2 文件   3 修复   4 检查点   5 扩展   6 守护   7 战前区   8 传输   9 遮挡"
	label_text += "\n← → 跳到状态    空格 播放／暂停    R 从头重播    Esc 取消并复位    F1 收起说明"
	if $Controls.text != label_text:
		$Controls.text = label_text
		get_window().title = "NieR:Panda | E.4 | " + title
