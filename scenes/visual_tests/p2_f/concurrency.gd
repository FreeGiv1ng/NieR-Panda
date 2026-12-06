extends "res://scenes/visual_tests/p2_e/composition/inspection.gd"

const Death := preload("res://scenes/visual_tests/p2_d/event_demo.gd")
const Cleaner := preload("res://scenes/visual_tests/p2_d/cleaner_demo.gd")
const ROOMS := ["R6", "R3", "R4", "R5", "H", "CP03"]
const OUTSIDE := ["WestSpine", "WestLeafA", "WestLeafB", "EastBase", "EastSlab", "EastRib", "FarArray", "FarArraySplit"]
const DASH_START := 0.54

var grade := 0
var death
var dash
var dash_clock := -1.0
var offstage: Array[Node3D] = []

func _ready() -> void:
	super._ready()
	select_room("R6")
	get_window().title = "NieR:Panda | P2-F.2 并发与功能辨识"

func select_room(id: String) -> void:
	death = null
	dash = null
	dash_clock = -1.0
	offstage.clear()
	super.select_room(id)
	if room.has_node("Surround"):
		for prop in OUTSIDE:
			var mesh = room.get_node_or_null("Surround/" + prop)
			if mesh != null:
				offstage.append(mesh)
	if key == "R6":
		death = Death.new()
		room.add_child(death)
		death.setup(room)
		death.select_case(1)
		dash = Cleaner.new()
		room.add_child(dash)
	sample_at(0)

func _sample_dash(t: float) -> void:
	var home := Vector3(0,0,8)
	if t < DASH_START:
		dash.reset_demo(home)
	else:
		if dash_clock < DASH_START or t < dash_clock:
			dash.reset_demo(home)
			dash.begin_dash(1)
			dash.advance(maxf(t - DASH_START, Cleaner.DASH_TIME) if t >= 0.72 else t - DASH_START)
		else:
			var age := maxf(t - DASH_START, Cleaner.DASH_TIME) if t >= 0.72 else t - DASH_START
			dash.advance(maxf(age - float(dash.elapsed), 0.0))
	dash_clock = t
	space.cleaner.position = dash.craft.position
	space.cleaner.hide()

func sample_at(seconds: float) -> void:
	if is_instance_valid(dash):
		_sample_dash(clampf(seconds,0,duration))
	super.sample_at(seconds)
	if is_instance_valid(death):
		death.sample(clip_time)
	apply_grade()
	_update_info()

func apply_grade() -> void:
	for prop in offstage:
		prop.visible = grade == 0
	# E.5 marks only decorative impact fragments as e5_detail in R5.
	low_detail = grade < 2
	apply_layers()
	if is_instance_valid(death):
		for cloud in death.clouds.values():
			cloud.visible = grade < 2
	if is_instance_valid(dash):
		for trail in dash.streams:
			trail.visible = grade < 2

func _update_info() -> void:
	if not is_instance_valid(probes):
		return
	var label := "人工并发 · R6 + 双敌瓦解与 CLEANER 抽离" if key == "R6" else "E.5 房卡预设"
	$Controls.text = "%s   %s   %.2f / %.2f s   %s   %s\n1–6 切换 R6/R3/R4/R5/H/CP03   ← → 事件   空格 暂停／继续   R 重播   Esc 重置\nF1 说明   F9 返回统一查看器   Q 完整／仅减场外／再减装饰碎片   D 样位   V 样位对象" % [key,label,clip_time,duration,cue_titles[cue],["完整","减 P3","减 P3 与 P2 装饰"][grade]]

func _input(event: InputEvent) -> void:
	if not is_instance_valid(probes) or not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: int = event.keycode
	if code >= KEY_1 and code <= KEY_6:
		select_room(ROOMS[code - KEY_1])
	elif code == KEY_F9:
		get_tree().change_scene_to_file("res://scenes/visual_tests/p2_f/inspection.tscn")
	elif code == KEY_Q:
		grade = (grade + 1) % 3
		apply_grade()
		_update_info()
	elif code in [KEY_LEFT,KEY_RIGHT,KEY_SPACE,KEY_R,KEY_ESCAPE,KEY_F1] or (key != "R6" and code in [KEY_D,KEY_V]):
		super._input(event)
