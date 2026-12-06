extends "res://scenes/visual_tests/p2_b/inspection.gd"

const Cards := preload("res://scenes/visual_tests/p2_e/composition/cards.gd")
const Space := preload("res://scenes/visual_tests/p2_e/composition/space.gd")
const Events := preload("res://scenes/visual_tests/p2_e/composition/events.gd")
const BossEvents := preload("res://scenes/visual_tests/p2_e/composition/boss_events.gd")
const Probes := preload("res://scenes/visual_tests/p2_e/composition/diagnostics.gd")
const TITLES := ["初次查杀", "外围感染", "损坏文件", "双追击与危险地面", "感染网络", "异常进程", "节点守护",
	"核心防线", "PANDA CORE", "修复连接廊", "紧凑检查点", "中段休整区", "CORE ACCESS", "系统异常区"]
const DETAIL_LAYER := 19
const POLLUTION_LAYER := 20

var key := ""
var space
var events
var probes
var cue_times: Array = []
var cue_titles: Array = []
var duration := 0.0
var clip_time := 0.0
var playing := false
var index := 0
var cue := 0
var low_detail := true
var pollution := true
var show_target := true
var target_was_visible := true

func _ready() -> void:
	super._ready()
	get_window().title = "NieR:Panda | P2-E.5 空间组合"
	select_room("T1")

func _inspect_pointer(_window_xy: Vector2, _label := "") -> void:
	pass

func select_room(id: String) -> void:
	if not Cards.KEYS.has(id):
		return
	playing = false
	key = id
	index = Cards.KEYS.find(id)
	$Stage/Envelopes.actors = {}
	$Stage/Envelopes.camera = null
	room.free()
	events = null
	room = Cards.make_room(key)
	room.name = "Room"
	stage.add_child(room)
	space = Space.new()
	room.add_child(space)
	space.configure(key)
	if key == "B":
		events = BossEvents.new()
	elif key in ["R3", "R4", "R5", "R6"]:
		events = Events.new()
	if events != null:
		room.add_child(events)
		events.configure(key, space)
		duration = events.duration
		cue_times = events.cue_times
		cue_titles = events.cue_titles
	else:
		duration = space.duration
		cue_times = space.cue_times
		cue_titles = space.cue_labels
	probes = Probes.new()
	room.add_child(probes)
	probes.configure(key, space)
	show_target = true
	target_was_visible = true
	low_detail = true
	pollution = true
	$Stage/Envelopes.actors = space.actors
	$Stage/Envelopes.camera = room.camera
	sample_at(0)

func _mark_detail(node: Node) -> void:
	if node is VisualInstance3D:
		node.layers = 1 << (DETAIL_LAYER - 1)
	for child in node.get_children():
		_mark_detail(child)

func apply_layers() -> void:
	for node in get_tree().get_nodes_in_group("e5_detail"):
		if room.is_ancestor_of(node):
			_mark_detail(node)
	for region in space.regions.values():
		region.fragments.layers = 1 << (POLLUTION_LAYER - 1)
	room.camera.set_cull_mask_value(DETAIL_LAYER, low_detail)
	room.camera.set_cull_mask_value(POLLUTION_LAYER, pollution)

func _restore_target() -> void:
	if not show_target and is_instance_valid(probes.target_node):
		probes.target_node.visible = target_was_visible

func _render_target() -> void:
	if not show_target and is_instance_valid(probes.target_node):
		target_was_visible = probes.target_node.visible
		probes.target_node.hide()

func set_target_shown(value: bool) -> void:
	_restore_target()
	show_target = value
	_render_target()
	_update_info()

func set_probe(value: int) -> void:
	_restore_target()
	show_target = true
	playing = false
	probes.set_probe(posmod(value, 3))
	sample_at(clip_time)

func sample_at(seconds: float) -> void:
	_restore_target()
	clip_time = clampf(seconds, 0, duration)
	space.sample_base(clip_time)
	if events != null:
		events.sample_at(clip_time)
	if probes.probe_index != 0:
		probes.resample()
	_render_target()
	cue = 0
	for i in cue_times.size():
		if clip_time >= float(cue_times[i]):
			cue = i
	apply_layers()
	if $Stage/Envelopes.visible:
		$Stage/Envelopes.queue_redraw()
	_update_info()

func _update_info() -> void:
	if probes == null:
		return
	var title: String = str(cue_titles[cue]) if cue < cue_titles.size() else ""
	var state := "播放" if playing else "暂停"
	var mode := ["房卡部署", "站位参考", "人工诊断"][int(probes.probe_index)] as String
	$Controls.text = ("%s　%s　 |　%s　%.2f / %.2f s　%s\n" % [key, TITLES[index], title, clip_time, duration, state]
		+ "1–9 战斗房　Tab 切换空间　[ / ] 前后场景　← / → 事件　空格 播放／暂停　R 重播　Esc 复位\n"
		+ "F1 说明　F2 坐标／可见网格包络　D 样位　V 样位对象　F3 低优先碎片　F4 污染碎片\n"
		+ "%s　%s　｜　对象 %s　低优先 %s　污染碎片 %s" % [mode, probes.description,
			"开" if show_target else "关", "开" if low_detail else "关", "开" if pollution else "关"])

func _process(delta: float) -> void:
	if playing:
		sample_at(minf(duration, clip_time + delta))
		if clip_time >= duration:
			playing = false
			_update_info()

func _input(event: InputEvent) -> void:
	if not is_instance_valid(probes) or not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: int = event.keycode
	if code >= KEY_1 and code <= KEY_9:
		select_room(Cards.KEYS[code - KEY_1])
		return
	match code:
		KEY_TAB:
			select_room(Cards.KEYS[9 if index < 9 else 9 + posmod(index - 8, Cards.KEYS.size() - 9)])
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			select_room(Cards.KEYS[posmod(index + (1 if code == KEY_BRACKETRIGHT else -1), Cards.KEYS.size())])
		KEY_RIGHT, KEY_LEFT:
			playing = false
			if not cue_times.is_empty():
				sample_at(cue_times[posmod(cue + (1 if code == KEY_RIGHT else -1), cue_times.size())])
		KEY_SPACE:
			if clip_time >= duration:
				sample_at(0)
			playing = not playing
		KEY_R:
			sample_at(0)
			playing = true
		KEY_ESCAPE:
			select_room(key)
			$Stage/Envelopes.hide()
		KEY_D:
			set_probe(probes.probe_index + 1)
		KEY_V:
			set_target_shown(not show_target)
		KEY_F1:
			$Controls.visible = not $Controls.visible
		KEY_F2:
			$Stage/Envelopes.visible = not $Stage/Envelopes.visible
			$Stage/Envelopes.queue_redraw()
		KEY_F3:
			low_detail = not low_detail
			apply_layers()
		KEY_F4:
			pollution = not pollution
			apply_layers()
	_update_info()

