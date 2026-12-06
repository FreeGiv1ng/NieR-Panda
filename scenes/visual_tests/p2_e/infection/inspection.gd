extends "res://scenes/visual_tests/p2_b/inspection.gd"

const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
const Presets := preload("res://scenes/visual_tests/p2_e/infection/presets.gd")
const Region := preload("res://assets/infection/region.gd")
const Marks := preload("res://scenes/visual_tests/p2_e/infection/event_marks.gd")
const CLEANER := preload("res://assets/models/p2_c/cleaner.tscn")
const ORB := preload("res://assets/models/p2_c/sphere.tscn")
const ROUNDS := [preload("res://assets/projectiles/p2_c/player.tscn"),
		preload("res://assets/projectiles/p2_c/y.tscn"), preload("res://assets/projectiles/p2_c/n.tscn")]
const BOSS := preload("res://assets/boss/panda_core.tscn")
const EXHIBITS := ["templates", "materials", "anchors", "R2", "R3", "B", "boundary", "recursive", "reinfection"]
const TITLES := ["五种模板", "三类感染与实体", "锚点与活动源", "R2 双危险区", "R3 局部网络",
		"B 房感染地面", "连续脉冲与格心", "递归净化", "再感染与源头停止"]
const COUNTS := [5, 13, 21, 29, 37]
const TEMPLATE_AT := [Vector2i(-8, -4), Vector2i(0, -4), Vector2i(8, -4), Vector2i(-5, 4), Vector2i(5, 4)]
const KINDS := ["普通 · 几何噪点", "伤害 · 交叉", "惯性 · 无向波纹"]
const BOUNDARIES := ["仅接触格边", "覆盖外围格心", "格心恰在圆周", "覆盖锚点中心", "同时覆盖两锚"]
const RELEASE_AT := [Vector2(6, 0), Vector2(5.3, 0), Vector2(5.5, 0), Vector2.ZERO, Vector2(0, 0.5)]
const RECURSIVE := ["净化 S → A、B、C", "净化 A → C", "仅外围格"]
const OUTER_AT := Vector2(-11.9, -5.0)

var exhibit := "templates"
var variant := 0
var profile := 3
var clip_time := 0.0
var duration := 0.0
var playing := true
var particles_enabled := true
var entities_enabled := true
var regions: Dictionary = {}
var centers: Dictionary = {}
var actors: Node3D
var effects: Marks
var network := Presets.new()
var network_room := ""
var timeline: Array = []
var consumed := 0
var latest := {}
var event_at := 0.0


func _ready() -> void:
	super._ready()
	select_exhibit("templates")


func select_exhibit(exhibit_name: String) -> void:
	if not EXHIBITS.has(exhibit_name):
		return
	exhibit = exhibit_name
	variant = 0
	# R2 is M, R3 is L and the Boss room is XL. The gallery uses the
	# corresponding E.1 cameras even when comparing a single sample.
	profile = 3 if exhibit in ["templates", "B"] else 2
	if exhibit in ["R2", "boundary", "anchors"]:
		profile = 1
	_rebuild()


func select_variant(index: int) -> void:
	variant = posmod(index, _variant_count())
	_rebuild()


func _variant_count() -> int:
	match exhibit:
		"templates": return 6
		"materials", "recursive": return 3
		"anchors": return 2
		"boundary": return 5
	return 1


func set_room_size(index: int) -> void:
	if exhibit != "materials":
		return
	profile = clampi(index, 0, 3)
	_rebuild()


func set_entities(enabled: bool) -> void:
	entities_enabled = enabled
	actors.visible = enabled
	_update_label()


func set_particles(enabled: bool) -> void:
	particles_enabled = enabled
	for zone in regions.values():
		zone.sample(clip_time, particles_enabled)
	_update_label()


func set_playing(enabled: bool) -> void:
	playing = enabled
	_update_label()


func _rebuild() -> void:
	regions.clear()
	centers.clear()
	network_room = ""
	network = Presets.new()
	timeline.clear()
	latest.clear()
	consumed = 0
	event_at = 0
	clip_time = 0
	duration = 0
	room.free()
	room = Profiles.create(profile)
	room.name = "Room"
	stage.add_child(room)
	actors = Node3D.new()
	actors.name = "Actors"
	room.add_child(actors)
	actors.visible = entities_enabled
	effects = Marks.new()
	effects.name = "EventMarks"
	room.add_child(effects)
	match exhibit:
		"templates":
			for i in COUNTS.size():
				if variant == 0 or variant == i + 1:
					_add_region("I-%02d" % COUNTS[i], TEMPLATE_AT[i] if variant == 0 else Vector2i.ZERO, COUNTS[i], 0)
		"materials":
			_add_region("Sample", Vector2i.ZERO, 37, variant)
			_place(CLEANER, Vector3(-2.4, 0, 1))
			_place(ORB, Vector3(-1.15, 0, 1))
			for i in 3:
				var shot := _place(ROUNDS[i], Vector3([0.0, 1.15, 2.4][i], 0.58, 1))
				shot.rotation.y = PI / 2
		"anchors":
			_add_region("Anchor", Vector2i(-2, 0), 5, 0)
			_add_region("S", Vector2i(2, 0), 0, 0, true)
			if variant == 1:
				for region in regions.values():
					region.set_state([], false)
		"R2", "R3", "B":
			_load_network(exhibit)
			if exhibit == "B":
				_place(BOSS, Vector3(0, 0, -2))
				_place(CLEANER, Vector3(0, 0, 10))
			elif exhibit == "R2":
				_place(CLEANER, Vector3(-1, 0, 6))
			else:
				_place(CLEANER, Vector3(0, 0, 8))
		"boundary":
			_load_network("R2" if variant == 4 else "TEST")
			timeline = [[0.8, "pulse", RELEASE_AT[variant]]]
			duration = 2.1
		"recursive":
			_load_network("R3")
			timeline = [[0.8, "pulse", [Vector2(0, -5), Vector2(-7, -5), OUTER_AT][variant]]]
			duration = 2.3
		"reinfection":
			_load_network("R3")
			timeline = [[0.60, "pulse", OUTER_AT], [1.35, "pulse", Vector2(-7, -5)],
					[1.95, "pulse", Vector2(11.9, -5)], [2.50, "reinfect"],
					[3.65, "pulse", Vector2(0, -5)], [4.85, "reinfect"]]
			duration = 5.6
	sample_at(0.0)
	_update_label()


func _add_region(id: String, center: Vector2i, count: int, kind: int, source := false) -> void:
	var region := Region.new()
	region.name = id
	region.position = Vector3(center.x, 0.0, center.y)
	room.add_child(region)
	region.configure(kind, Presets.cells(count), source)
	regions[id] = region
	centers[id] = center


func _load_network(room_id: String) -> void:
	network_room = room_id
	network.reset(room_id)
	for spec in Presets.zones(room_id):
		_add_region(spec.id, spec.center, spec.template, spec.kind, spec.source)


func _place(asset: PackedScene, at: Vector3) -> Node3D:
	var node := asset.instantiate() as Node3D
	actors.add_child(node)
	node.position = at
	return node


func _apply_state() -> void:
	for id in network.data:
		var state: Dictionary = network.data[id]
		regions[id].set_state(state.remaining, state.infected)


func _event(key: Array) -> void:
	if key[1] == "pulse":
		latest = network.pulse(key[2])
	else:
		latest = network.reinfect()
	event_at = key[0]
	latest["action"] = key[1]
	_apply_state()


func sample_at(seconds: float) -> void:
	var t := maxf(0.0, seconds)
	if t < clip_time and not timeline.is_empty():
		network.reset(network_room)
		for region in regions.values():
			region.reset_visuals()
		consumed = 0
		latest.clear()
		event_at = 0.0
		_update_label()
	clip_time = t
	var changed := false
	while consumed < timeline.size() and float(timeline[consumed][0]) <= t:
		var key: Array = timeline[consumed]
		for region in regions.values():
			region.sample(key[0], particles_enabled)
		_event(key)
		consumed += 1
		changed = true
	for region in regions.values():
		region.sample(t, particles_enabled)
	effects.sample_event(latest, t - event_at, centers)
	if changed:
		_update_label()


func _process(delta: float) -> void:
	if playing and is_instance_valid(effects):
		if duration > 0 and clip_time + delta >= duration:
			sample_at(duration)
			set_playing(false)
		else:
			sample_at(clip_time + delta)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		super._input(event)
		return
	if not is_node_ready() or not focused or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			select_exhibit(EXHIBITS[event.keycode - KEY_1])
			set_playing(true)
		KEY_LEFT, KEY_RIGHT:
			select_variant(variant + (1 if event.keycode == KEY_RIGHT else -1))
			set_playing(true)
		KEY_V:
			set_room_size((profile + 1) % 4)
		KEY_P:
			set_particles(not particles_enabled)
		KEY_E:
			set_entities(not entities_enabled)
		KEY_SPACE:
			if not playing and duration > 0 and clip_time >= duration:
				sample_at(0)
			set_playing(not playing)
		KEY_R, KEY_ESCAPE:
			sample_at(0)
			set_playing(event.keycode == KEY_R)
		KEY_F1:
			$Controls.visible = not $Controls.visible


func _update_label() -> void:
	var description: String = TITLES[EXHIBITS.find(exhibit)]
	match exhibit:
		"templates":
			description += "  /  " + ("全模板" if variant == 0 else "I-%02d" % COUNTS[variant - 1])
		"materials":
			description += "  /  " + KINDS[variant]
		"anchors":
			description += "  /  " + ("活动" if variant == 0 else "已净化")
		"boundary":
			description += "  /  " + BOUNDARIES[variant]
		"recursive":
			description += "  /  " + RECURSIVE[variant]
	var event_text := ""
	if not timeline.is_empty():
		if consumed == 0:
			event_text = "释放前"
		elif latest.action == "pulse":
			event_text = "脉冲释放于 (%.1f, %.1f)" % [latest.at.x, latest.at.y]
		else:
			event_text = "已恢复感染" if not latest.restored.is_empty() else "源已净化，传播停止"
	var title := "%s  ·  %s    %s" % [Profiles.NAMES[profile], description, event_text]
	get_window().title = "NieR:Panda | E.3 | " + title
	$Controls.text = title + ("" if playing else "    暂停") + "\n1 模板   2 材质   3 锚点   4 R2   5 R3   6 Boss   7 边界   8 递归   9 再感染\n← →  对照     V  材质房型     P  碎片     E  实体     空格  暂停／继续\nR  重播     Esc  重置并暂停     F1  说明"
