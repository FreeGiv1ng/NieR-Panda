extends "res://tools/p4_b/space_check.gd"

## Formal card and encounter clock, with explicitly positioned boundary probes.
## The unassisted campaign routes have separate input, combat and account traces.
const Flow := preload("res://scripts/levels/p4_b_flow.gd")
const Vitals := preload("res://scripts/player/vitals.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
const ROWS := [
	["A", Vector2i(-7,-5), 21, 0], ["B", Vector2i(7,-5), 21, 0],
	["C", Vector2i(-7,0), 13, 0], ["D", Vector2i(6,3), 21, World.INERTIA],
	["E", Vector2i(-6,3), 5, 0], ["S", Vector2i(0,-5), 0, 0],
]
var flow: Flow
var hud: Vitals


func run() -> void:
	root.size = Vector2i(1920,1080)
	s = Session.new()
	root.add_child(s)
	hud = Vitals.new()
	hud.session = s
	root.add_child(hud)
	results.ledger = []
	results.geometry = {}
	results.composition = []
	results.balance_inputs = []
	await templates_and_meter()
	await preparation()
	await compare_pressure(false)
	await compare_pressure(true)
	for extended: bool in [false,true]:
		for local: bool in [false,true]:
			await compare_route(extended,local)
	for offset: float in [-0.001, 0.0, 0.001]:
		await timing(offset, false, false)
	await timing(0.0, true, false)
	await timing(0.0, true, true)
	await source_and_terminal()
	s.free()
	hud.free()
	results.engine = Engine.get_version_info().string
	var out := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	out.store_string(JSON.stringify(results,"",true,true) + "\n")
	out.close()
	print("P4-C network: ", results.checks.size(), " checks, failures=", results.failures)
	quit(0 if results.failures.is_empty() else 1)


func fresh(at: Vector3, id := "R3") -> void:
	var spec := Spec.new()
	spec.card = StringName(id)
	var ok := s.replace_room(spec,17,World.new(),5,5,T.ENERGY_MAX,at,Space.create(spec))
	assert(ok)
	s.set_physics_process(false)
	player = s.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	s.combat.resolved.connect(func(event):
		results.events.append({"case":label,"card":str(s.card),"event":event.duplicate(true)}))
	s.resources.recorded.connect(func(receipt):
		var copy: Dictionary = receipt.duplicate()
		copy.erase("session_id")
		results.ledger.append({"case":label, "receipt":copy}))
	s.room.sync_space(s.grid,s.logic_seconds)
	await physics_frame


func event_rows(kind: String) -> Array:
	return results.events.filter(func(r): return r["case"] == label and r.event.type == kind)


func templates_and_meter() -> void:
	label = "正式净区、部分格、真实 HUD 与再感染"
	await fresh(Vector3(0,0,8))
	deploy()
	for row: Array in ROWS:
		var id := "R3." + str(row[0])
		var zone: Dictionary = s.grid.zones[id]
		var region = s.infection_view.regions[id]
		var cells := []
		for offset: Vector2i in s.grid.remaining(id):
			var point: Vector2i = zone.center + offset
			cells.append([point.x, point.y])
		results.geometry[id] = {"center":[zone.center.x,zone.center.y],"cells":cells,"kind":zone.kind}
		check(zone.center == row[1] and zone.kind == row[3] and cells.size() == row[2]
			and region.source == (id == "R3.S") and s.grid.infected(id), id + " 房卡位置、模板、地面与源身份",cells)
	var changed := s.grid.pulse("R3", Vector3(-10.9,0,-8.5))
	check(not changed.removed.is_empty() and s.mission.progress() == 0, "只清外围格保持 0%",changed)
	for row: Array in [[Vector3(9,0,5),20], [Vector3(-8,0,6),40], [Vector3(-9,0,0),60],
			[Vector3(9,0,-6),80], [Vector3(-9,0,-6),100]]:
		changed = s.grid.pulse("R3",row[0])
		hud._process(0.0)
		check(is_equal_approx(s.mission.progress(),row[1]) and is_equal_approx(hud._progress * 100,row[1])
			and s.mission.status == "active", "实际五区与 HUD " + str(row[1]) + "%", changed)
	# A directed deadline in this probe causes a real combat reinfection.
	s.mission.next_spread = s.logic_seconds + STEP
	step()
	step()
	hud._process(0.0)
	check(event_rows("reinfection").size() == 1 and is_equal_approx(hud._progress,0.4),
		"真实传播后 100% 降至 40%",event_rows("reinfection"))
	for local: String in ["A","B","C","D","E"]:
		var id := "R3." + local
		var dynamic_zone := local in ["A","B","C"]
		var region = s.infection_view.regions[id]
		var cells := s.grid.remaining(id)
		check(s.grid.infected(id) == dynamic_zone and (cells == s.grid.zones[id].original if dynamic_zone else cells.is_empty())
			and region.anchor_infected == dynamic_zone and region.current_cells == cells,
			id + " 锚点、完整模板与显示",cells)


func advance(move := Vector2.ZERO, pulse := false) -> void:
	step(move, false, pulse)
	flow.advance(STEP)


func preparation() -> void:
	label = "准备区待机、跨房净化与回返"
	await fresh(Vector3(0,0,-2.4), "LINK-03")
	s.grid.set_terminal("R2","success") # upstream fixture; continuous routes earn this result
	flow = Flow.new(s, "user://p4c-network-probe")
	flow.phase = "passage"
	flow._refresh_gates()
	for i in 18:
		advance(Vector2.UP)
		if s.card == &"R3":
			break
	check(s.card == &"R3" and flow.phase == "prepare" and s.deployment == null, "经真实移动进入 R3 准备区",player.position)
	advance(Vector2.ZERO, true)
	var h02 := "LINK-03.H-02"
	check(s.grid.is_clean("LINK-03","H-02") and event_rows("infection_pulse").back().event.change.direct.has(h02),
		"准备区向后跨房付费净化 H-02",player.position)
	for i in 505:
		advance()
	hud._process(0.0)
	check(s.logic_seconds > 8 and not is_finite(s.mission.next_spread) and not hud._warning
		and event_rows("reinfection").is_empty(), "门内准备超过 8 秒，无传播或预警",s.logic_seconds)
	var paused := s.mission.export_state(s.logic_seconds)
	var restored := Mission.new("R3",s.grid,30)
	check(restored.restore_state(paused,30.0,{}) and not is_finite(restored.next_spread),
		"准备区任务快照保留未启动时钟",paused)
	# D's southernmost row is at local z=5. Approach it from inside the
	# two-cell prep strip without touching the battle line (z < 8.5).
	for i in 30:
		if player.position.z <= 9.45:
			break
		advance(Vector2.UP)
	for i in 70:
		if player.position.x >= 5.5:
			break
		advance(Vector2.RIGHT)
	advance(Vector2.ZERO,true)
	var remaining_d := s.grid.remaining("R3.D")
	check(flow.phase == "prepare" and remaining_d.size() < 21 and not remaining_d.is_empty()
		and s.mission.progress() == 0, "准备区内提前部分净化 D，任务进度仍为零",
		[player.position,remaining_d,event_rows("infection_pulse").back().event.change])
	for i in 100:
		if player.position.x <= 0.3:
			break
		advance(Vector2.LEFT)
	for i in 50:
		advance(Vector2.DOWN)
		if s.card == &"LINK-03":
			break
	check(s.card == &"LINK-03" and s.grid.function_state("H-02") == "ready", "返回走廊后继承已净化修复舱",player.position)
	while s.logic_seconds < s.resources.pulse_ready or s.resources.energy < T.PULSE_COST:
		advance()
	advance(Vector2.ZERO, true)
	check(event_rows("infection_pulse").back().event.change.direct.has(h02) and s.grid.remaining("R3.D") == remaining_d,
		"走廊南北门槛实际脉冲没有清到 R3 地面",event_rows("infection_pulse").back().event.change)
	for i in 65:
		advance(Vector2.UP)
		if flow.phase == "battle":
			break
	var born := s.logic_seconds
	check(flow.phase == "battle" and flow.closed_gates.R3_ENTRY and s.mission.next_spread == born + 8.0,
		"重新进入并越过准备区才封门、部署并起算 8 秒",[born,s.mission.next_spread])
	check(s.grid.remaining("R3.D") == remaining_d and s.infection_view.regions["R3.D"].current_cells == remaining_d,
		"返回 R3 开战时保留 D 的部分格和实际网格",remaining_d)
	# Keep the source active under the actual clock while removing only the opposition.
	clear_enemies()
	var warned := -1.0
	while s.logic_seconds < born + 8.1 and s.mission.status == "active":
		advance()
		hud._process(0.0)
		if warned < 0 and hud._warning:
			warned = s.logic_seconds
	var bursts := event_rows("reinfection")
	check(warned >= born + 7.0 - 0.000001 and warned <= born + 7.0 + STEP + 0.000001
		and bursts.size() == 1 and is_equal_approx(bursts[0].event.time,born+8.0),
		"真实预警打开与首轮传播截止",[born,warned,bursts])
	check(s.mission.status == "active" and s.mission.progress() == 0 and not s.mission.gate_open(),
		"先歼灭仍须治理",s.mission.export_state(s.logic_seconds))


func compare_pressure(extended: bool) -> void:
	label = "相同站位压力/" + ("四敌" if extended else "两圆柱")
	await fresh(Vector3(0,0,8))
	var roster := Cards.roster("R3")
	if not extended:
		roster = roster.filter(func(row): return row.kind in ["N03-R","N03"])
	check(s.deploy_enemies(roster), "正式房卡配置部署",roster)
	var peak := 0
	var rest_peak := 0
	var seen := {}
	for i in 290:
		step()
		peak = maxi(peak,s.combat.shots.size())
		var residual := 0
		for orb: Dictionary in s.combat.shots.values():
			if not orb.has("source_key"):
				continue
			seen[orb.source_key] = true
			if orb.source_key == "R3.N03-R" and s.logic_seconds >= 3.5 and s.logic_seconds < 5.5:
				residual += 1
		rest_peak = maxi(rest_peak,residual)
	results.composition.append({"case":label,"elapsed":s.logic_seconds,"hp":s.combat.hp,"peak":peak,
		"spinning_residual_during_rest_peak":rest_peak,"emitters_observed":seen.keys(),"roster":roster})
	check(s.logic_seconds >= 4.8 and s.mission.required.size() == roster.size() and peak > 0 and rest_peak > 0
		and seen.has("R3.N03-R") and seen.has("R3.N03") and seen.has("R3.N01") == extended,
		"同一驻足输入比较四向旋转停发残弹与混合环",results.composition.back())


func contact_shots(exclude := "") -> void:
	for id: String in s.mission.required:
		if id == exclude:
			continue
		for hp in s.combat.targets[id].hp:
			shoot(s.combat.targets[id].pose.origin,Vector3.RIGHT)


# Both rosters receive the same navigation and targeting policy. Each tick
# projects the live target to a screen coordinate and uses the real input path.
func balance_step(move := Vector2.ZERO, fire := false, pulse := false) -> void:
	var aim: Vector3 = player.position + Vector3.FORWARD
	var target := ""
	if fire:
		for id: String in ["R3.N03","R3.N04","R3.N01","R3.N03-R"]:
			if s.combat.targets.has(id) and s.combat.targets[id].hp > 0:
				aim = s.combat.targets[id].pose.origin
				target = id
				break
	var screen: Vector2 = s.room.camera.unproject_position(aim)
	player.set_replay_input(move,screen,true,not target.is_empty(),false,pulse)
	var at := s.logic_seconds
	s._physics_process(STEP)
	results.balance_inputs.append([label,at,move,screen,target,pulse,player.position,s.combat.hp,
		s.resources.energy,s.mission.progress(),s.combat.shots.size(),s.mission.status])


func approach_pulse(point: Vector2, fire_on_move := false) -> bool:
	for i in 320:
		if s.mission.status != "active":
			return false
		var delta := point - Vector2(player.position.x,player.position.z)
		if delta.length() > 0.45:
			balance_step(delta.normalized(),fire_on_move)
		elif s.logic_seconds >= s.resources.pulse_ready and s.resources.energy >= T.PULSE_COST:
			balance_step(Vector2.ZERO,false,true)
			balance_step()
			return true
		else:
			balance_step()
	return false


func compare_route(extended: bool, local: bool) -> void:
	label = "配对治理/%s/%s" % ["四敌" if extended else "两圆柱","局部" if local else "源头"]
	await fresh(Vector3(0,0,8))
	var roster := Cards.roster("R3")
	if not extended:
		roster = roster.filter(func(row): return row.kind in ["N03-R","N03"])
	check(s.deploy_enemies(roster), "同一房卡启动阵容对照",roster)
	# Source first for this comparison, or D/E/A while leaving S active.
	var anchors := [Vector2(6,4),Vector2(-6,5.5),Vector2(-8,-6)] if local else [Vector2(0,-4),Vector2(6,4)]
	for point: Vector2 in anchors:
		if not await approach_pulse(point, local):
			break
	var after_pulses := [s.mission.progress(),s.combat.hp,s.resources.energy,s.logic_seconds]
	for i in 1100:
		if s.mission.status != "active":
			break
		var alive := false
		for target: Dictionary in s.combat.targets.values():
			alive = alive or target.hp > 0
		if not alive and local:
			if not await approach_pulse(Vector2(-8,-6)):
				break
		else:
			balance_step(Vector2.ZERO,true)
	var attempts := event_rows("infection_pulse").size()
	results.composition.append({"case":label,"elapsed":s.logic_seconds,"hp":s.combat.hp,"energy":s.resources.energy,
		"progress":s.mission.progress(),"source_infected":s.grid.infected("R3.S"),"status":s.mission.status,
		"after_pulses":after_pulses,"paid_pulses":attempts})
	check(s.mission.status == "success" and s.mission.progress() == 80 and s.combat.hp > 0
		and s.grid.infected("R3.S") == local and after_pulses[0] == 80,
		"两条治理路线按相同策略达标",results.composition.back())


func timing(offset: float, last_enemy: bool, deadly: bool) -> void:
	label = "DEC-117/spread_offset=%s/last=%s/lethal=%s" % [offset,last_enemy,deadly]
	await fresh(Vector3(-9,0,-5))
	deploy()
	# The precondition clears the two static zones. The last pulse and contacts
	# below go through the actual currency, emission, damage and mission owners.
	s.grid.pulse("R3", Vector3(9,0,5))
	s.grid.pulse("R3", Vector3(-8,0,6))
	if last_enemy:
		contact_shots("R3.N01")
	var at := STEP
	s.mission.next_spread = at + offset
	step()
	if last_enemy:
		shoot(s.combat.targets["R3.N01"].pose.origin,Vector3.RIGHT)
	if deadly:
		s.combat.spawn_shot("n",player.position + Vector3.UP * T.SHOT_HEIGHT,Vector3.RIGHT,
			at,0.0,s.combat.hp)
	step(Vector2.ZERO,false,true)
	step()
	var expected := "failure" if deadly else ("success" if last_enemy else "active")
	check(s.mission.status == expected and is_equal_approx(s.mission.progress(),40.0 if offset > 0 else 80.0),
		"先后关系、A→C 与实际终态",[s.mission.status,s.mission.progress(),s.combat.hp])
	var cycles := event_rows("reinfection")
	var pulses := event_rows("infection_pulse")
	check(cycles.size() == 1 and pulses.size() == 1 and absf(cycles[0].event.time - at - offset) < 1e-9
		and pulses[0].event.time == at, "付款净化与再感染按各自绝对时刻结算",[cycles,pulses])
	if last_enemy:
		var deaths := event_rows("target_death").filter(func(r): return r.event.target == "R3.N01")
		check(deaths.size() == 1 and deaths[0].event.time == at and s.mission.terminal_at == at,
			"最后一敌与净化真正同刻，统一锁定",deaths)


func source_and_terminal() -> void:
	label = "停源、成功后留场"
	await fresh(Vector3(0,0,-5))
	deploy()
	step(Vector2.ZERO,false,true)
	var change: Dictionary = event_rows("infection_pulse").back().event.change
	check(change.direct == ["R3.S"] and change.visited.has("R3.C") and s.mission.progress() == 60,
		"S 单点递归 A、B、C",change)
	contact_shots()
	step()
	check(s.mission.status == "active" and s.mission.progress() == 60, "六成加全灭继续活动")
	for i in 490:
		step()
	check(event_rows("reinfection").is_empty(), "停源跨过原八秒截止无传播",s.logic_seconds)
	# Leave D infected while winning through E to test the terminal inertia rule.
	for i in 240:
		var d: Vector3 = Vector3(-6,0,3) - player.position
		if d.length() < 1:
			break
		step(Vector2(d.x,d.z).normalized())
	step(Vector2.ZERO,false,true)
	step()
	var ended := s.mission.terminal_at
	check(s.mission.gate_open() and s.mission.progress() == 80 and s.grid.infected("R3.D")
		and s.grid.floor_at("R3",Vector3(6,0,3)) == 0, "成功后开门且未净化 D 失去惯性",ended)
	for i in 500:
		step()
	check(event_rows("mission_terminal").size() == 1 and s.mission.terminal_at == ended and s.combat.shots.is_empty()
		and s.combat.spawn_shot("n",player.position,Vector3.RIGHT,s.logic_seconds) == 0,
		"留场越过下一截止，终态稳定且拒绝新威胁",s.logic_seconds)
	var revision := s.grid.revision
	var balance := s.resources.energy
	# D remains infected on this successful map. A fresh paid pulse changes
	# the actual world and HUD after the terminal has already been locked.
	for i in 250:
		var toward_d: Vector3 = Vector3(6,0,3) - player.position
		if toward_d.length() < 1.0:
			break
		step(Vector2(toward_d.x,toward_d.z).normalized())
	step(Vector2.ZERO,false,true)
	step()
	hud._process(0.0)
	var last_change: Dictionary = event_rows("infection_pulse").back().event.change
	check(last_change.changed.has("R3.D") and s.grid.revision > revision and s.resources.energy < balance
		and s.mission.progress() == 100.0 and hud._progress == 1.0 and s.mission.status == "success"
		and s.grid.room_terminal("R3") == "success" and s.mission.terminal_at == ended and s.mission.gate_open()
		and event_rows("mission_terminal").size() == 1 and s.combat.shots.is_empty(),
		"终态后付费清除 D 使世界与 HUD 由 80% 到 100%，同一成功时刻及开门状态保留",
		{"world_revision":[revision,s.grid.revision],"energy":[balance,s.resources.energy],"at":s.logic_seconds,
			"terminal_at":ended,"progress":s.mission.progress(),"change":last_change})
