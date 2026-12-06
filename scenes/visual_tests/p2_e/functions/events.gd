extends Node3D

# All times are display cues on an external inspection clock.
const Region := preload("res://assets/infection/region.gd")
const Layout := preload("res://scenes/visual_tests/p2_e/functions/layout.gd")
const Network := preload("res://scenes/visual_tests/p2_e/infection/presets.gd")
const Marks := preload("res://scenes/visual_tests/p2_e/infection/event_marks.gd")
const Supply := preload("res://scenes/visual_tests/p2_e/functions/supply.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const Mask := preload("res://assets/effects/p2_d/grid_mask.gd")
const REELS := {
	"gallery": [[0.0], ["六类实体与 CLEANER"], 0.0],
	"r1": [[0,.8,1.6,2.55], ["三份文件感染","A 外围一格恢复","仅净化 A","净化 B 并递归恢复 C"], 3.6],
	"repair": [[0,.65,1.30,2.0,2.70,3.50], ["感染锁定","已净化 · 上一房待成功","上一房成功 · 待领取","满血 · 保留奖励","模拟自动领取","已消耗"], 4.1],
	"checkpoint": [[0,.65,1.35,2.05,2.75,3.55], ["待主动确认","明确跳过","新样例 · 待确认","模拟写入失败","重新确认 · 写入成功","已激活"], 4.2],
	"rest": [[0,.70,1.45,2.25,3.10,3.70,4.50], ["F 感染 · 晶体锁定","F 净化 · 解锁","待领取","模拟领取容量","容量已消耗","CP-02 激活 · P-02 开放","另一样例 · 明确跳过也开放"], 5.2],
	"r5": [[0,.50,.95,1.40,1.85,2.15,2.45,2.75,3.05,3.35,4.15,4.80],
			["守护未启动","有效 · 玩家在外","玩家中心在边界","玩家在区域内","有效命中 · 5/6","4/6","3/6","低完整度 · 2/6","1/6","毁坏 · 撤销供能","独立成功样例 · 3/6","成功稳定 · 撤销供能"], 5.5],
	"core": [[0,.80,1.60], ["单向抵达 · 待确认","模拟成功建立","已激活"], 2.25],
	"transport": [[0,.60,1.20,1.95,2.45,3.25], ["R6 待成功 · 锁定","R6 成功 · 可用","离场抽离","区域切换示意","抵达重组","恢复"], 3.85]
}
const PULSES := [Vector2(-4,6), Vector2(-4,4), Vector2(5,-3)]

var exhibit: String
var entities: Dictionary
var cleaner: Node3D
var home: Vector3
var cue_times: Array
var cue_labels: Array
var duration: float
var cue := 0
var zones := {}
var centers := {}
var network := Network.new()
var marks: Marks
var pulse_record := {}
var pulse_index := 0
var supply: Supply
var clouds := {}
var mask := Mask.new()
var exit_parts: Array[Node3D] = []
var last_seconds := -1.0
var visual_states := {}


func configure(viewer: Node) -> void:
	exhibit = viewer.exhibit
	entities = viewer.entities
	cleaner = viewer.cleaner
	home = cleaner.position
	var reel: Array = REELS[exhibit]
	cue_times = reel[0]
	cue_labels = reel[1]
	duration = reel[2]
	if exhibit in ["core", "rest"]:
		var gates: Node3D = viewer.room.get_node("Gates")
		gates.show()
		for block: Node3D in gates.get_children():
			if block.position.z < 0:
				exit_parts.append(block)
			else:
				block.visible = exhibit == "core"
	match exhibit:
		"r1":
			network.reset("R1")
			for zone in network.layout:
				_attach_region(zone.id, zone.center, zone.template)
			marks = Marks.new()
			add_child(marks)
		"repair", "rest":
			var id := "H-01" if exhibit == "repair" else "F"
			var at: Vector3 = entities[id].position
			_attach_region(id, Vector2i(roundi(at.x), roundi(at.z)), 0)
			if exhibit == "repair":
				# The bay deck covers floor level. Mount the infection stamp on its central medallion.
				zones[id].anchor.position.y = 0.29
		"r5":
			supply = Supply.new()
			add_child(supply)
		"core", "transport":
			var landing := Vector3(0, 0, 3) if exhibit == "core" else Vector3(3, 0, 0)
			_landing_marker(landing)
			if exhibit == "transport":
				mask.bind(cleaner)
				for kind in ["extract","transfer","reconstruct"]:
					var cloud := Fragments.new()
					cloud.name = kind.capitalize()
					add_child(cloud)
					cloud.configure(kind, 22 if kind == "transfer" else 36,
						Color("#68968a"), Color("#e4e9df"), 0.145, 0.85, 807 + clouds.size())
					clouds[kind] = cloud
	sample_at(0.0)


func _attach_region(id: String, center: Vector2i, count: int) -> void:
	var region := Region.new()
	add_child(region)
	region.position = Vector3(center.x, 0.0, center.y)
	region.configure(Network.NORMAL, Network.cells(count))
	zones[id] = region
	centers[id] = center


func _landing_marker(at: Vector3) -> void:
	# Four inset right angles on the receiving floor. It has no portal controls.
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("#728b84")
	ink.roughness = 0.9
	for i in 4:
		var turn := Node3D.new()
		add_child(turn)
		turn.position = at
		turn.rotation.y = i * PI / 2
		for leg in 2:
			var blade := MeshInstance3D.new()
			var tile := BoxMesh.new()
			tile.size = Vector3(.45,.015,.075) if leg == 0 else Vector3(.075,.015,.45)
			blade.mesh = tile
			blade.material_override = ink
			blade.position = Vector3(.63,.017,.82) if leg == 0 else Vector3(.82,.017,.63)
			blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			turn.add_child(blade)


func sample_at(seconds: float) -> void:
	var t := clampf(seconds, 0.0, duration)
	cue = 0
	for i in range(1, cue_times.size()):
		if t + 0.000001 < float(cue_times[i]):
			break
		cue = i
	var age := maxf(0.0,t - float(cue_times[cue]))
	match exhibit:
		"gallery":
			for pair in [["R1.A","restored"],["H-01","ready"],["CP-01","active"],
					["Capacity","ready"],["R5","intact"]]:
				_pose(pair[0], pair[1], age)
			var available := Layout.portal_available("P-01", {"story": true, "CP-01": entities["CP-01"].state})
			_pose("P-01", "ready" if available else "locked", age)
		"r1":
			_files(t)
		"repair":
			_pose("H-01", ["infected","conditional","ready","full","success","spent"][cue], age)
			_anchor("H-01", cue == 0, t)
			cleaner.position = home if cue < 3 else Vector3(-2.15, 0, -10.52)
		"checkpoint":
			_pose("CP-03", ["ready","skipped","ready","failed","success","active"][cue], age)
		"rest":
			_pose("F", "infected" if cue == 0 else "restored", age)
			_anchor("F", cue == 0, t)
			_pose("Capacity", ["locked","unlocked","ready","success","spent","spent","spent"][cue], age)
			_pose("CP-02", "active" if cue == 5 else ("skipped" if cue == 6 else "ready"), age)
			var available := Layout.portal_available("P-02", {"CP-02": entities["CP-02"].state})
			_pose("P-02", "ready" if available else "locked", age)
			for block in exit_parts:
				block.visible = not available
			cleaner.position = Vector3(3,0,0.92) if cue in [3,4] else home
		"r5":
			_guardian(age, t)
		"core":
			_pose("CP-BOSS", ["ready","success","active"][cue], age)
			for block in exit_parts:
				block.visible = cue == 0
		"transport":
			_transport(age)
	last_seconds = t


func _pose(id: String, state: String, age: float, integrity := 6) -> void:
	var key := [state, integrity]
	if visual_states.get(id, []) != key:
		entities[id].set_state(state, integrity)
		visual_states[id] = key
	entities[id].sample(age)


func _anchor(id: String, infected: bool, t: float) -> void:
	var region: Region = zones[id]
	if region.anchor_infected != infected:
		region.set_state([], infected)
	if id == "H-01":
		region.anchor.visible = infected
	region.sample(t)


func _files(t: float) -> void:
	if t < last_seconds:
		pulse_index = 0
		pulse_record.clear()
		network.reset("R1")
		for region: Region in zones.values():
			region.reset_visuals()
	while pulse_index < cue:
		var at := float(cue_times[pulse_index + 1])
		pulse_record = network.pulse(PULSES[pulse_index])
		pulse_record.action = "pulse"
		for id: String in zones:
			var region: Region = zones[id]
			region.sample(at)
			region.set_state(network.data[id].remaining, network.data[id].infected)
		pulse_index += 1
	for id: String in zones:
		var region: Region = zones[id]
		region.sample(t)
		var clean_at: float = cue_times[2] if id == "A" else cue_times[3]
		var state := "infected"
		var state_age := t
		if not region.anchor_infected:
			state_age = t - clean_at
			state = "cleansed" if state_age < 0.34 else "restored"
		elif region.current_cells.size() < 5:
			state = "partial"
		_pose("R1." + id, state, state_age)
	marks.sample_event(pulse_record, t - float(cue_times[pulse_index]), centers)


func _guardian(age: float, t: float) -> void:
	var level: int = [6,6,6,6,5,4,3,2,1,0,3,3][cue]
	var state: String = ["intact","intact","intact","intact","hit","hit","hit",
			"low","low","destroyed","hit","stable"][cue]
	_pose("R5", state, age, level)
	cleaner.position = home
	if cue == 1:
		cleaner.position = Vector3(-6.9,0,5.8)
	elif cue == 2:
		cleaner.position = Vector3(-6,0,5.8)
	supply.set_supply(cue > 0 and cue not in [9,11], cleaner.position, t)


func _transport(age: float) -> void:
	var source: Vector3 = entities["P-03"].position
	var target := Vector3(3,0,0)
	var a := source + Vector3.UP * 0.35
	var b := target + Vector3.UP * 0.35
	var route_height := Vector3.UP * 1.35
	var available := Layout.portal_available("P-03", {"R6": "success" if cue >= 1 else "pending"})
	var states := ["locked","ready","transit","transit","transit","arrived"]
	_pose("P-03", states[cue] if available else "locked", age)
	# The source platform remains behind. Only an inert arrival marker exists at target.
	var extract := age / 0.75 if cue == 2 else 1.0
	var transfer := age / 0.50 if cue == 3 else 1.0
	var reconstruct := age / 0.80 if cue == 4 else 1.0
	clouds.extract.sample(extract, a, a + route_height)
	clouds.transfer.sample(transfer, a + route_height, b + route_height)
	clouds.reconstruct.sample(reconstruct, b + route_height, b)
	cleaner.position = target if cue >= 4 else source
	# Place the feet on the actual departure plate while its surface is visible.
	if cue <= 2:
		cleaner.position.y = 0.24
	var removed := 0.0
	if cue == 2:
		removed = smoothstep(0.0, 1.0, extract)
	elif cue == 3:
		removed = 1.0
	elif cue == 4:
		removed = 1.0 - smoothstep(0.0, 1.0, reconstruct)
	mask.set_progress(removed)
