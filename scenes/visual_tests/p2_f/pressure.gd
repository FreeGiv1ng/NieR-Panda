extends Control

const Base := preload("res://scenes/visual_tests/p2_b/inspection.tscn")
const Mixed := preload("res://scenes/visual_tests/p2_e/mixed.tscn")
const Composition := preload("res://scenes/visual_tests/p2_e/composition/inspection.tscn")
const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
const Flights := preload("res://scenes/visual_tests/p2_e/composition/flights.gd")
const BossEvents := preload("res://scenes/visual_tests/p2_e/composition/boss_events.gd")
const Scan := preload("res://scenes/visual_tests/p2_e/boss/scan.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const LEVELS := ["空场", "单项白弹", "E.1 有限组合", "B03 参考密集窗口", "跨阶段超额合成"]
const EDGE_KEYS := ["T1","R2","R3","B"]
var view
var flights
var fx
var level := 0
var mode := "load"
var edge_index := 0
var clock := 0.0
var period := 2.0
var playing := true

func _ready() -> void:
	set_load_level(0)

func _mount(scene: PackedScene) -> void:
	if is_instance_valid(view):
		view.free()
	flights = null
	fx = null
	view = scene.instantiate()
	add_child(view)
	move_child(view,0)
	view.set_process_input(false)
	view.set_process(false)
	view.hud.hide()
	if view.has_node("Controls"):
		view.get_node("Controls").hide()
	get_window().title = "NieR:Panda | P2-F 压力查看器"

func _bare() -> void:
	_mount(Base)
	view.room.free()
	view.room = Profiles.create(3)
	view.stage.add_child(view.room)

func _add_flights() -> void:
	flights = Flights.new()
	view.room.add_child(flights)
	flights.half_extent = Vector2(view.room.clear_columns,view.room.clear_rows) * 0.5 - Vector2.ONE * 0.4425

func _boss_scene() -> void:
	_mount(Composition)
	view.select_room("B")
	_add_flights()

func set_load_level(index: int) -> void:
	level = clampi(index,0,4)
	mode = "load"
	period = 2.0
	if level < 2:
		_bare()
		if level == 1:
			_add_flights()
			flights.line("W",Vector2(-13,-3),Vector2.RIGHT,0,2,"single",16)
	elif level == 2:
		_mount(Mixed)
		period = view.PERIOD
	else:
		_boss_scene()
		# Use the accepted phase III model and field with the B03 clock below.
		view.sample_at(3.20)
		view.events.hide()
		_rotation(0.8,10,"B03")
		# Previous cycle's B02 exists until each straight trajectory hits a wall.
		_ring(-1.5,"previous-B02")
		_player_tracks()
		if level == 4:
			_extra_tracks()
	replay()
	_info()

func _muzzle() -> float:
	return float(view.events.muzzle_lead)

func _enemy(kind: String, direction: Vector2, at: float, id: String) -> void:
	var center := Vector2(0,-2)
	flights.line(kind,center + direction * _muzzle(),direction,at,9,id,5)
	flights.tracks.back().actor.position.y = view.events.flight_y

func _rotation(start: float, waves: int, id: String) -> void:
	for i in waves:
		for arm in 4:
			var direction := Vector2.DOWN.rotated(deg_to_rad(13.5*i+90.0*arm))
			_enemy("Y" if arm % 2 == 0 else "N", direction, start+0.3*i,id)

func _ring(at: float, id: String) -> void:
	for i in 20:
		_enemy("Y" if i%2 == 0 else "N",Vector2.DOWN.rotated(TAU*i/20.0),at,id)

func _player_tracks() -> void:
	# Four shots/s is a diagnostic input stream at the E.5 white shot speed.
	for i in 18:
		flights.line("W",Vector2(0,9.36),Vector2.UP,i*0.25,2,"player-probe",16)

func _extra_tracks() -> void:
	for j in 6:
		var at := 0.35 + 0.48*j
		_ring(at,"synthetic-B02")
		for i in 5:
			_enemy("Y",Vector2.DOWN.rotated(deg_to_rad(-40+20*i)),at+0.15,"synthetic-B04")
		_enemy("Y",Vector2.DOWN.rotated(0.23),at+0.08,"synthetic-B01")
	_rotation(0.96,10,"synthetic-B03")

func set_boss(stress: bool) -> void:
	mode = "boss-synthetic" if stress else "boss-reference"
	_boss_scene()
	if stress:
		# Shift a second B03 train +2.4 phase seconds; B05 remains untouched.
		_rotation(3.2,10,"synthetic-B03")
	period = view.duration
	replay()
	_info()

func set_edge(index: int) -> void:
	mode = "edge"
	edge_index = posmod(index,4)
	_mount(Composition)
	view.select_room(EDGE_KEYS[edge_index])
	if edge_index == 2:
		view.set_probe(2)
	_add_flights()
	var half := Vector2(view.room.clear_columns,view.room.clear_rows)*0.5
	var z := half.y - 0.65
	for i in 3:
		flights.line(["N","Y","W"][i], Vector2(half.x-6.0,z-0.55*i),Vector2.RIGHT,0,2,"corner-probe",3.0 if i<2 else 4.0)
	# Behind the bright wall and through the near wall shadow; artificial crossing.
	flights.line("W",Vector2(half.x-2.2,half.y-4.0),Vector2.DOWN,0,2,"wall-probe",4.0)
	if edge_index == 1:
		# White shield of the actual R2 N04-S at (6,-6).
		flights.line("W",Vector2(0,-6),Vector2.RIGHT,0,2,"white-shield-probe",8.0)
	period = 1.6
	replay()
	_info()

func set_white_probe() -> void:
	mode = "white-probe"
	_mount(Composition)
	view.select_room("R5")
	view.sample_at(0.0)
	_add_flights()
	# Artificial traversals across a real white node and through opaque wall geometry.
	# These samples continue beyond the field expressly to measure visibility.
	flights.half_extent += Vector2(2,2)
	flights.line("W",Vector2(-6,4),Vector2.RIGHT,0,1.35,"guardian-crossing",16.0)
	flights.line("W",Vector2(4,3.0),Vector2.DOWN,0,1.35,"wall-shadow-crossing",16.0)
	period = 1.35
	replay()
	_info()

func set_single_fx() -> void:
	mode = "single-fx"
	_bare()
	fx = Fragments.new()
	view.room.add_child(fx)
	fx.configure(&"transfer",8,Color("#9fb6c2"),Color("#b2c4ce"),0.088,0.12,193)
	period = 1.2
	replay()
	_info()

func sample_at(t: float) -> void:
	clock = fposmod(t,period)
	var when := clock
	if mode == "single-fx":
		fx.sample(clock/0.63,Vector3(-3,0.43,0),Vector3(3,0.28,0))
	elif mode.begins_with("boss"):
		view.sample_at(clock)
		when = clock - BossEvents.THIRD + 5.5
		if mode == "boss-synthetic" and clock < BossEvents.THIRD:
			when = -10.0
	elif mode == "edge":
		view.sample_at(0.18)
	elif mode == "white-probe":
		pass
	elif level == 2:
		view.sample(clock)
	elif level >= 3:
		when = 2.0 + clock
		view.space.cleaner.position = Vector3(0,0,10)
	if is_instance_valid(flights):
		flights.sample_at(when)
		if level >= 3 and mode == "load" or mode == "boss-synthetic":
			for tr in flights.tracks:
				if tr.kind != "W" and tr.actor.visible:
					tr.actor.position.y = view.events.flight_y

func get_shot_counts() -> Dictionary:
	var result := {"Y":0,"N":0,"W":0}
	if mode == "load" and level == 2:
		return {"Y":11,"N":10,"W":1}
	if is_instance_valid(flights):
		for tr in flights.tracks:
			if tr.actor.visible:
				result[tr.kind] += 1
	if mode.begins_with("boss"):
		var e = view.events
		for i in e.ring.size():
			result["Y" if i%2 == 0 else "N"] += int(e.ring[i].visible)
		for tr in e.remnants:
			result["Y" if int(tr.arm)%2 == 0 else "N"] += int(tr.shot.visible)
		for i in e.scan.shots.size():
			result["N" if i%3 == 1 else "Y"] += int(e.scan.shots[i].visible)
		result.W += int(e.white.visible)
	return result

func replay() -> void:
	sample_at(0.0)
	playing = true

func set_paused(value: bool) -> void:
	playing = not value

func _process(delta: float) -> void:
	if playing:
		sample_at(clock+delta)

func _info() -> void:
	var label: String = LEVELS[level] if mode == "load" else mode
	$Help.text = "%s    1–5 负载档    B 参考 Boss    X 合成 Boss    C 四房近墙    T 单项传输    V 白弹通过守护／白墙\n空格 暂停／恢复    R 重播    F1 说明    F2 多事件并发" % label

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5: set_load_level(event.keycode-KEY_1)
			KEY_B: set_boss(false)
			KEY_X: set_boss(true)
			KEY_C: set_edge(edge_index+1 if mode == "edge" else 0)
			KEY_V: set_white_probe()
			KEY_T: set_single_fx()
			KEY_SPACE: set_paused(playing)
			KEY_R: replay()
			KEY_F1: $Help.visible = not $Help.visible
			KEY_F2:
				var path := "res://scenes/visual_tests/p2_f/concurrency.tscn"
				if ResourceLoader.exists(path):
					get_tree().change_scene_to_file(path)
