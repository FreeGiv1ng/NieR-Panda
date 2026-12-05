extends "res://scenes/visual_tests/p2_b/inspection.gd"
## 隔离展示使用同一个模拟时钟。事件前后留出观察时间。

const TITLES := ["", "敌人瓦解", "消弹 / 墙击 / N 穿越", "三格门禁", "数据抽离闪避",
	"生成重组", "定向传输", "死亡解体", "并发与 R2 弹丸", "区域离场与抵达"]
const EVENT_START := 0.45
@onready var events = $Stage/Room/Events
@onready var cleaner = $Stage/Room/Cleaner
var selection := 8
var variant := 0
var elapsed := 0.0
var playing := true
var looping := false
var slow := false
var basic := false
var automatic := true
var show_reference := false


func _ready() -> void:
	super._ready()
	events.setup(room)
	select_demo(8)


func select_demo(id: int, option: int = 0) -> void:
	events.clear()
	selection = id
	variant = option
	elapsed = 0.0
	playing = true
	cleaner.visible = id in [4, 7, 8, 9]
	cleaner.reset_demo(Vector3(-2, 0, 1.4) if id in [4, 8, 9] else Vector3.ZERO)
	cleaner.set_basic(basic)
	cleaner.set_diagnostics(show_reference)
	if id in [4, 8]:
		cleaner.prepare_dash(1 if id == 8 else option)
	if id in [1, 2, 3, 5, 6, 8]:
		events.select_case(id, option, basic)
		events.sample(0.0)
	_title()


func _title() -> void:
	get_window().title = "NieR:Panda | P2-D %d · %s · 变体 %d · %s · %s · %s" % [
		selection, TITLES[selection], variant, "¼×" if slow else "1×",
		"基础" if basic else "标准", "暂停" if not playing else ("重复" if looping else "单次")]


func end_time() -> float:
	match selection:
		4: return 1.40 if variant == 5 else 1.05
		7: return 1.90
		9: return 2.85
	return events.duration()


func _process(delta: float) -> void:
	if automatic and playing:
		if elapsed >= end_time() and looping and selection != 7:
			select_demo(selection, variant)
		else:
			advance_time(delta * (0.25 if slow else 1.0))


# 分割越过事件边界的大帧，确保原速、慢放和逐帧使用同一时序。
func advance_time(delta: float) -> void:
	var end := minf(elapsed + delta, end_time())
	var boundaries: Array[float] = [EVENT_START]
	if selection == 4 and variant == 5:
		boundaries.append(0.72)
	if selection == 9:
		boundaries.append_array([1.32, 2.20])
	for moment in boundaries:
		if elapsed < moment and moment <= end:
			cleaner.advance(moment - elapsed)
			elapsed = moment
			_dispatch(moment)
	cleaner.advance(end - elapsed)
	elapsed = end
	if selection in [1, 2, 3, 5, 6, 8]:
		events.sample(elapsed)
	if end >= end_time() and (not looping or selection == 7):
		playing = false
		_title()


func _dispatch(moment: float) -> void:
	match selection:
		4: cleaner.begin_dash(variant if moment == EVENT_START else 1)
		7: cleaner.begin_death()
		8: cleaner.begin_dash(1)
		9:
			if moment == EVENT_START:
				cleaner.begin_region()
			elif moment == 1.32:
				cleaner.region_arrive()
			else:
				cleaner.region_ready()


func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if not event is InputEventKey:
		super._input(event)
		return
	if not focused or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key >= KEY_1 and key <= KEY_9:
		select_demo(key - KEY_0)
		return
	match key:
		KEY_TAB: select_demo(8)
		KEY_R: select_demo(selection, variant)
		KEY_SPACE:
			if elapsed >= end_time() and selection != 7:
				select_demo(selection, variant)
			else:
				playing = not playing
		KEY_L: looping = not looping
		KEY_S: slow = not slow
		KEY_B:
			basic = not basic
			select_demo(selection, variant)
		KEY_V:
			show_reference = not show_reference
			cleaner.set_diagnostics(show_reference)
		KEY_N:
			if selection == 4 or selection == 5:
				var variants := 6 if selection == 4 else 3
				select_demo(selection, (variant + 1) % variants)
		KEY_PERIOD:
			playing = false
			advance_time(0.012)
	_title()
