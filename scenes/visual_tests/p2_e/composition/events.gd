extends Node3D

const Cards := preload("res://scenes/visual_tests/p2_e/composition/cards.gd")
const Flights := preload("res://scenes/visual_tests/p2_e/composition/flights.gd")
const Relations := preload("res://scenes/visual_tests/p2_e/composition/relations.gd")
const Marks := preload("res://scenes/visual_tests/p2_e/infection/event_marks.gd")
const Supply := preload("res://scenes/visual_tests/p2_e/functions/supply.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const BODY := preload("res://assets/projectiles/p2_c/shot_sphere.tres")
const REELS := {
	"R3": [[0.0,0.60,1.35,1.95,2.50,3.65,4.85],
		["房卡起点与五区","取样 · A 外围逐格恢复","取样 · A 净化并传至 C","取样 · B 外围恢复","S 直接恢复 A／B／C","取样 · 停源并递归净化","停源后再感染无效"],5.35],
	"R4": [[0.0,0.52,1.65,2.80],["核心只保护 N01","G1 安全生成预告","一只 N04 子代出现","核心移除 · N01 恢复黑色"],3.65],
	"R5": [[0.0,0.45,1.62,2.45,3.40,4.25,4.78],
		["首批 N01 与守护起点","切至末批 · 节点 2/6，区内供能","白弹拦截一颗 Y","另一颗 Y 命中 · 1/6","节点毁坏 · 撤销供能","独立成功样例 · 3/6","守护结束 · 撤销供能"],5.30],
	"R6": [[0.0,0.52,1.65,2.80],["核心只保护复制源","G1 生成预告 · 旋转 YNYN","N04 子代已生成","核心移除 · 复制源解保"],4.05],
}
const CASTS := [Vector2(-11.9,-5),Vector2(-7,-5),Vector2(11.9,-5),Vector2.ZERO,Vector2(0,-5),Vector2.ZERO]

var key := ""
var space
var duration := 0.0
var cue_times: Array = []
var cue_titles: Array = []
var cue := 0
var flights := Flights.new()
var relation: Relations
var marks: Marks
var centers := {}
var last_event := {}
var previous := -1.0
var applied := 0
var supply: Supply
var impact: Fragments
var intercept: Fragments
var contact := Vector3.ZERO
var node_contact := Vector3.ZERO
var guard_state := ""
var guard_level := -1


func configure(room_id: String, visual_space) -> void:
	key = room_id
	space = visual_space
	var reel: Array = REELS[key]
	cue_times = reel[0]
	cue_titles = reel[1]
	duration = reel[2]
	add_child(flights)
	flights.half_extent = Vector2(12.05,10.05) if key in ["R3","R6"] else Vector2(10.05,8.05)
	match key:
		"R3":
			marks = Marks.new()
			add_child(marks)
			for zone in space.ground.layout:
				centers[zone.id] = zone.center
			_rotation()
			for shot_time: float in [0.25,2.05]:
				flights.burst("N03", _xz("N03"), shot_time, 16, PI / 11, true)
			_white(_xz("CLEANER"), _xz("N03"), 0.04)
			_white(CASTS[1], _xz("N03-R"), 1.40)
			_white(CASTS[4], _xz("N03"), 4.04)
			_trim_r3_pulse_samples()
		"R4","R6":
			var target_id := "N01" if key == "R4" else "S-V01"
			var child: Node3D = space.add_actor("G1-N04","N04",Cards.SPAWNS[key]["G1"])
			relation = Relations.new()
			add_child(relation)
			relation.configure_pair(space.actors["S-V02"], space.actors[target_id], child)
			if key == "R6":
				_rotation()
			else:
				var emitter := _xz("N01")
				var aim := (_xz("CLEANER") - emitter).normalized()
				flights.line("Y", emitter + aim * 0.8, aim, 0.34, 1.80, "N01")
			var shooter := _xz("CLEANER")
			var source := _xz("S-V02")
			var heading := (source-shooter).normalized()
			var origin := shooter + heading * 0.56
			var travel := (origin.distance_to(source) - 0.59 - 0.26)/16.0
			flights.line("W", origin, heading, 2.80-travel, travel,"CLEANER",16)
		"R5":
			_setup_guardian()
	sample_at(0.0)


func _xz(id: String) -> Vector2:
	var point: Vector3 = space.actors[id].position
	return Vector2(point.x,point.z)


func _white(origin: Vector2, target: Vector2, at: float) -> void:
	var dir := (target-origin).normalized()
	var start := origin + dir * 0.56
	flights.line("W", start, dir, at, start.distance_to(target)/16.0, "CLEANER",16)


func _rotation() -> void:
	# Finite excerpt from two firing windows with a real quiet interval.
	for at: float in [0.12,0.42,0.72,2.00,2.30,2.60]:
		flights.burst("N03-R", _xz("N03-R"), at, 4, PI/4 + deg_to_rad(45.0)*at, key == "R6")


func _trim_r3_pulse_samples() -> void:
	# Precompute end times only for this authored display reel. A surviving N
	# stays visible through the excerpt; no runtime hit detection is installed.
	for i in [0,1,2,4]:
		var at: float = cue_times[i+1]
		for track: Dictionary in flights.tracks:
			if track.kind == "Y" and track.born <= at and at < track.end:
				var pos: Vector2 = track.origin + track.velocity * (at - float(track.born))
				if pos.distance_to(CASTS[i]) <= space.ground.PULSE_RADIUS + BODY.radius:
					track.end = at


func _setup_guardian() -> void:
	# The two 10 s enemies have been cleared in the later sample. The first
	# shooter is still present; the last N02 and N04 use their own card slots.
	for index in [3,4]:
		var row: Array = Cards.R5_DEPLOY[index]
		space.add_actor(row[1],row[1],row[2])
	supply = Supply.new()
	add_child(supply)
	var detail := Node3D.new()
	detail.name = "ImpactFragments"
	detail.add_to_group("e5_detail")
	add_child(detail)
	impact = _chips(detail, "NodeHit", Color("#71787b"),Color("#d9945c"),0.12)
	intercept = _chips(detail,"Cancel",Color("#ddddce"),Color("#cf8a57"),0.085)
	var point := Vector2(0,-0.55)
	var player := _xz("CLEANER")
	var nose_dir := (point-player).normalized()
	var touching := point - nose_dir * BODY.radius
	var white_end := touching - nose_dir * 0.26
	var start := player + nose_dir * 0.58
	var white_secs := start.distance_to(white_end)/16.0
	flights.line("W",start,nose_dir,1.62-white_secs,white_secs,"CLEANER",16)
	var launch := _xz("N01") + Vector2.DOWN * 0.85
	var y_secs := launch.distance_to(point)/5.0
	flights.line("Y",launch,Vector2.DOWN,1.62-y_secs,y_secs,"N01")
	contact = Vector3(touching.x, Flights.HEIGHT,touching.y)
	# Card reference reach for this visual contact only.
	var node_center := _xz("Guardian")
	var target := node_center - Vector2.DOWN * (0.75 + BODY.radius)
	var seconds := launch.distance_to(target)/5.0
	flights.line("Y",launch,Vector2.DOWN,2.45-seconds,seconds,"N01")
	node_contact = Vector3(0,Flights.HEIGHT,node_center.y-0.75)
	# Representative N02 fan: only its centre lane reaches the node. Other
	# lanes persist until the terminal sample clears all remaining threats.
	var from := _xz("N02")
	var aim := (node_center-from).normalized()
	var lifetime := (from.distance_to(node_center) - 0.80 - 0.75 - BODY.radius)/5.0
	for deg: float in [-30,-15,0,15,30]:
		var dir := aim.rotated(deg_to_rad(deg))
		flights.line("Y", from + dir * 0.80, dir, 3.4-lifetime,lifetime,"N02")
	_white(player, _xz("N02"),2.40)


func _chips(holder: Node3D,label: String,first: Color,second: Color,size_value: float) -> Fragments:
	var bits := Fragments.new()
	bits.name = label
	holder.add_child(bits)
	bits.configure(&"dissolve",10,first,second,size_value,0.57,label.hash())
	return bits


func sample_at(seconds: float) -> void:
	var t := clampf(seconds,0.0,duration)
	cue = 0
	for i in range(1,cue_times.size()):
		if t + 0.000001 >= float(cue_times[i]):
			cue = i
	flights.sample_at(t)
	match key:
		"R3": _sample_network(t)
		"R4","R6":
			relation.pose_pair(t)
			space.actors.CLEANER.look_at(space.actors["S-V02"].position)
		"R5": _sample_guardian(t)
	previous = t


func _sample_network(t: float) -> void:
	if previous > t:
		applied = 0
		last_event.clear()
		space.ground.reset("R3")
		for region in space.regions.values():
			region.reset_visuals()
	while applied < cue:
		var at: float = cue_times[applied+1]
		for region in space.regions.values():
			region.sample(at)
		if applied in [3,5]:
			last_event = space.ground.reinfect()
			last_event.action = "reinfect"
		else:
			last_event = space.ground.pulse(CASTS[applied])
			last_event.action = "pulse"
		space.draw_ground(at)
		applied += 1
	space.draw_ground(t)
	marks.sample_event(last_event,t-float(cue_times[applied]),centers)
	var at := Vector2(0,8)
	if cue > 0:
		var last_cast: int = [0,0,1,2,2,4,4][cue]
		at = CASTS[last_cast]
	space.actors.CLEANER.position = Vector3(at.x,0,at.y)
	space.actors.CLEANER.look_at(space.actors["N03-R" if cue==2 else "N03"].position)


func _sample_guardian(t: float) -> void:
	var levels := [6,2,2,1,0,3,3]
	var states := ["intact","low","low","low","destroyed","intact","stable"]
	if guard_state != states[cue] or guard_level != levels[cue]:
		guard_state = states[cue]
		guard_level = levels[cue]
		space.actors.Guardian.set_state(guard_state,guard_level)
	space.actors.Guardian.sample(t - float(cue_times[cue]))
	space.actors.N02.visible = cue > 0 and cue < 5
	var pursuer: Node3D = space.actors.N04
	pursuer.visible = space.actors.N02.visible
	var birth: Vector2 = Cards.R5_DEPLOY[4][2]
	var player: Vector3 = space.actors.CLEANER.position
	space.actors.CLEANER.look_at(Vector3(0,0,-0.55) if t<2.1 else space.actors.N02.position)
	pursuer.position = Vector3(birth.x,0,birth.y).move_toward(player,clampf(t-0.45,0.0,2.95)*0.9)
	pursuer.look_at(Vector3(player.x,0,player.z), Vector3.UP)
	var aim: Vector2 = _xz("Guardian")
	space.actors.N02.look_at(Vector3(aim.x,0,aim.y), Vector3.UP)
	supply.set_supply(cue not in [4,6], player,t)
	intercept.sample((t-1.62)/0.16 if t >= 1.62 else 1.0,contact,contact)
	var when := 3.40 if t >= 3.40 else 2.45
	var point := node_contact
	if t >= 3.40:
		point = space.actors.Guardian.position.move_toward(space.actors.N02.position,0.75) + Vector3.UP * Flights.HEIGHT
	impact.sample((t-when)/0.23 if t >= when else 1.0,point,point)
