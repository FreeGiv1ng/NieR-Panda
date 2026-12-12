extends "res://scripts/recovery/run_recovery.gd"

const Area := preload("res://scripts/levels/p4_b_space.gd")
const Cards := preload("res://scripts/levels/p4_b_cards.gd")
const Guard := preload("res://scripts/levels/p4_e_guard.gd")
const TRANSFER_SECONDS := 0.45

var phase := ""
var closed_gates := {}
var guard_expanded := true # Read by the archived P4-E route sampler.
var guard_blocking := true
var guard_node_first := false
var r6_expanded := true
var _sealed_entries := {}
var _transfer_age := 0.0
var _tutorial_recorded := false
var _next_marker_attempt := 0.0
var _boss_intro_left := 0.0
var _boss_repeat := false


func start_campaign(seed_value: int) -> bool:
	configure_campaign()
	if not session.start(_spec("T1"), seed_value):
		return false
	_reset_phase()
	return true


func configure_campaign() -> void:
	session.room_factory = Area.create
	session.side_capacity = true
	session.implicit_checkpoint_skips = true


func leave_campaign() -> void:
	session.stop()
	modal = ""
	phase = ""
	victory_locked = false
	completion_saved = false
	_completion_payload.clear()
	last_error = ""


func reload_tutorial() -> bool:
	if modal != "pause" or session.card not in [&"T1", &"T2"]:
		return false
	if session.card == &"T1":
		_teaching_entry.clear()
	if not _retry_tutorial():
		return false
	_reset_phase()
	return true


func new_game(confirmed: bool, skip_tutorial := false) -> bool:
	if not super.new_game(confirmed, skip_tutorial):
		return false
	_reset_phase()
	return true


func retry() -> bool:
	if session.card not in [&"T1", &"T2"] or failure_reason().is_empty():
		var record := slot_info()
		if record.state != "checkpoint" or not Schema.POINTS.has(record.snapshot.checkpoint):
			return _reject("当前阶段没有可恢复的检查点")
	if not super.retry():
		return false
	_reset_phase()
	return true


func _reset_phase() -> void:
	session.suspend_controls(false)
	_transfer_age = 0.0
	_sealed_entries.clear()
	closed_gates.clear()
	_tutorial_recorded = false
	_next_marker_attempt = 0.0
	_boss_repeat = session.card == &"ACCESS" and _owned_checkpoint == "CP-BOSS"
	_boss_intro_left = 0.0
	# A T2 retry resumes inside the combat boundary. At CP-01 the saved
	# world's T2 terminal distinguishes a played route from a skipped one;
	# either route can have the independent tutorial-complete profile marker.
	var played_t2 := session.grid.room_terminal("T2") == "success"
	if session.card == &"T2" or played_t2:
		_sealed_entries.T2_ENTRY = true
	if session.card == &"STORY":
		if not played_t2:
			_sealed_entries.STORY_ENTRY = true
		_enter_story()
	elif session.card == &"REST":
		_sealed_entries.R2_ENTRY = true
		_sealed_entries.R3_ENTRY = true
		phase = "passage"
	elif session.card == &"LINK-05":
		_sealed_entries.R5_ENTRY = true
		session.room.guard_integrity = _missions.R5.integrity
		phase = "passage"
	elif session.card == &"ACCESS":
		phase = "boundary"
	else:
		phase = "prepare"
	_refresh_gates()
	session.room.sync_space(session.grid, session.logic_seconds)


func _enter_story() -> void:
	if session.grid.story_complete():
		phase = "passage"
	else:
		phase = "story"
		session.suspend_controls(true)
		_event("support_offline", {"room":"STORY"})


func _event(kind: StringName, detail: Dictionary) -> void:
	resolved.emit(kind, session.generation, session.logic_seconds, detail)


func advance(delta: float) -> void:
	if not session.active() or victory_locked or not modal.is_empty() or not failure_reason().is_empty():
		return
	if phase in ["extract", "reconstruct"]:
		_advance_transfer(delta)
		return
	if phase == "story":
		# Dialogue holds the session clock while the incoming pan and zoom settle.
		session.room.advance_camera(delta)
		return
	var card := str(session.card)
	var position: Vector3 = session.room.get_node("Cleaner").position
	if phase == "boss_intro":
		_boss_intro_left -= delta
		session.room.advance_camera(delta)
		if _boss_intro_left <= 0.0 and session.room.boss_camera_settled():
			session.suspend_controls(false)
			if session.start_boss():
				phase = "battle"
				_event("battle_started", {"room":"B"})
			else:
				phase = "error"
				last_error = "核心战斗无法初始化"
				session.suspend_controls(true)
		return
	if card == "B" and session.boss != null and session.boss.victory_earned():
		accept_victory(session.generation,session.boss.victory_earned)
		if victory_locked:
			phase = "victory"
		return
	if phase == "battle" and session.mission.status == "success":
		_capture_terminal()
		phase = "clear"
	if card == "T2" and session.mission.status == "success" and not _tutorial_recorded:
		if session.logic_seconds >= _next_marker_attempt:
			_tutorial_recorded = mark_tutorial_completed()
			_next_marker_attempt = session.logic_seconds + 1.0
	if phase == "prepare":
		if card == "B":
			if position.z <= 10.0:
				_sealed_entries.B_ENTRY = true
				_boss_intro_left = 0.35 if _boss_repeat else 2.0
				phase = "boss_intro"
				session.suspend_controls(true)
				_event("core_activation", {"repeat":_boss_repeat,"intro_seconds":_boss_intro_left})
			_refresh_gates()
			_walk(card, position)
			session.room.sync_space(session.grid,session.logic_seconds)
			return
		var edge: float = session.room.clear_rows * 0.5 - 2.0
		var entered := position.x > -8.0 if card == "R5-S" else position.z < edge
		if entered:
			if not _start_encounter(card):
				phase = "error"
				last_error = "必要敌人部署失败 · " + card
				session.suspend_controls(true)
				push_error(last_error)
				return
			phase = "battle"
			if card == "R3":
				session.mission.next_spread = session.logic_seconds + session.mission.spread_period
			if card in ["T2", "R2", "R3", "R5", "R6"]:
				_sealed_entries[card + "_ENTRY"] = true
			# The R6 preparation strip still permits returning to CP-03.
			if card == "R6":
				_skip_checkpoint("CP-03")
			_event("battle_started", {"room":card})
	_refresh_gates()
	_walk(card, position)
	session.room.sync_space(session.grid, session.logic_seconds)


func _start_encounter(card: String) -> bool:
	if card in ["R5","R5-S"]:
		if card == "R5":
			session.mission.node_first = guard_node_first
		return Guard.start_waves(session)
	return session.deploy_enemies(Cards.roster(card, r6_expanded), Cards.protections(card), Cards.sources(card), Cards.budget(card))


func _walk(card: String, p: Vector3) -> void:
	match card:
		"T1":
			if phase == "clear" and p.z < -10.5:
				_cross("T2")
		"T2":
			if phase == "prepare" and p.z > 6.5:
				_cross("T1")
			elif phase == "clear" and p.z < -10.5 and _tutorial_recorded:
				_cross("STORY")
		"STORY":
			if not _sealed_entries.has("STORY_ENTRY") and p.z > 4.5:
				_cross("T2")
		"R1":
			if phase == "clear" and p.z < -8.5:
				_cross("LINK-02")
		"LINK-02":
			if p.z > 2.5:
				_cross("R1")
			elif p.z < -2.5:
				_cross("R2")
		"R2":
			if phase == "prepare" and p.z > 8.5:
				_cross("LINK-02")
			elif phase == "clear" and p.z < -8.5:
				_cross("LINK-03")
		"LINK-03":
			if p.z > 2.5:
				_cross("R2")
			elif p.z < -2.5:
				_cross("R3")
		"R3":
			if phase == "prepare" and p.z > 10.5:
				_cross("LINK-03")
			elif phase == "clear" and p.z < -14.5:
				_cross("REST")
		"REST":
			if p.z > 6.5:
				_cross("R3")
		"R4":
			if phase == "clear" and p.z < -8.5:
				_cross("LINK-04")
		"LINK-04":
			if p.z > 2.5:
				_cross("R4")
			elif p.z < -2.5:
				_cross("R5")
		"R5":
			if phase == "prepare" and p.z > 8.5:
				_cross("LINK-04")
			elif phase == "clear" and p.z < -8.5:
				_cross("LINK-05")
			elif phase == "clear" and p.x > 16.5:
				_cross("R5-S")
		"R5-S":
			if phase in ["prepare","clear"] and p.x < -10.5:
				_cross("R5")
		"LINK-05":
			if p.z > 1.5:
				_cross("R5")
			elif p.z < -2.5 and session.grid.access_ready("R6"):
				_cross("R6")
		"R6":
			if phase == "prepare" and p.z > 10.5:
				_cross("LINK-05")
		"ACCESS":
			if p.z < -9.5 and session.grid.access_ready("B"):
				_cross("B")
		"B":
			if phase == "prepare" and p.z > 12.5:
				_cross("ACCESS")


func _cross(destination: String) -> void:
	var previous := str(session.card)
	var from: Array = World.Config.FRAMES[previous]
	var to: Array = World.Config.FRAMES[destination]
	var offset := World.Config.origin(previous) - World.Config.origin(destination)
	if previous == "R5":
		session.room.guard_integrity = session.mission.integrity
	if from[0] != to[0] or not session.enter_frame(_spec(destination), offset):
		return
	if session.mission.status == "success":
		if _missions.has(destination):
			session.mission.restore_state(_missions[destination], session.logic_seconds, {})
		phase = "clear"
	elif destination == "STORY":
		_enter_story()
	elif destination == "ACCESS":
		phase = "boundary"
	elif destination == "REST" or destination.begins_with("LINK-"):
		phase = "passage"
	else:
		phase = "prepare"
		if destination == "T2":
			_teaching_entry = session.grid.snapshot()
		elif destination == "R3":
			# Walking back across the preparation area must not consume a cycle.
			session.mission.next_spread = INF
		elif destination == "R5":
			Guard.prepare(session, guard_blocking)
	if destination == "R5":
		if phase == "clear":
			session.infection_view.set_guard_blocking(guard_blocking)
		session._sync_view(session.logic_seconds)
	_refresh_gates()
	_event("frame_entered", {"from":previous, "to":destination, "offset":offset})


func _refresh_gates() -> void:
	var gates := _sealed_entries.duplicate()
	for id in ["T1", "T2", "R1", "R2"]:
		gates[id] = session.grid.room_terminal(id) != "success"
	if session.room.sector == "DATA":
		gates.R3 = session.grid.room_terminal("R3") != "success"
	elif session.room.sector == "PROCESS":
		gates.R4 = session.grid.room_terminal("R4") != "success"
		gates.R5 = session.grid.room_terminal("R5") != "success"
		gates.R5_SIDE = gates.R5
		gates["R5-S_ENTRY"] = gates.R5 or (session.card == &"R5-S" and phase == "battle")
		gates.R6_ENTRY = gates.has("R6_ENTRY") or not session.grid.access_ready("R6")
	elif session.room.sector == "CORE":
		gates.ACCESS_EXIT = not session.grid.access_ready("B")
	gates.STORY = not session.grid.access_ready("P-01")
	if gates != closed_gates:
		closed_gates = gates
		session.room.set_gates(gates)
		session.combat.set_room_walls(session.room)


func can_checkpoint() -> String:
	var id := super.can_checkpoint()
	if session.suspended:
		return ""
	if id == "CP-02" and session.grid.access_ready("P-02"):
		var position: Vector3 = session.room.get_node("Cleaner").position
		var portal_distance := position.distance_to(_portal_center("P-02"))
		if portal_distance <= 1.1 and portal_distance < position.distance_to(Schema.POINTS[id][1]):
			return ""
	return id


func interact() -> bool:
	if not modal.is_empty() or session.card not in [&"STORY", &"REST", &"R6"]:
		return false
	if phase == "story":
		if not acknowledge_story():
			return false
		phase = "passage"
		session.suspend_controls(false)
		_event("independent_execution", {"room":"STORY"})
		return true
	if not can_transfer():
		return false
	phase = "extract"
	_transfer_age = 0.0
	session.suspend_controls(true)
	_event("transfer_departure", {"portal":_outgoing_portal()})
	return true


func can_transfer() -> bool:
	if not modal.is_empty() or session.card not in [&"STORY", &"REST", &"R6"] or phase not in ["passage", "clear"]:
		return false
	var portal := _outgoing_portal()
	var p: Vector3 = session.room.get_node("Cleaner").position
	return session.grid.access_ready(portal) and p.distance_to(_portal_center(portal)) <= 1.1


func _portal_center(portal: String) -> Vector3:
	match portal:
		"P-02":
			var point: Vector2 = World.Config.FUNCTIONS[portal][2]
			return Vector3(point.x, 0, point.y)
		"P-03":
			return Area.P03_POINT
	return Area.PORTAL_POINT


func _outgoing_portal() -> String:
	match session.card:
		&"R6": return "P-03"
		&"REST": return "P-02"
	return "P-01"


func transfer_progress() -> float:
	return clampf(_transfer_age / TRANSFER_SECONDS, 0.0, 1.0)


func _advance_transfer(delta: float) -> void:
	_transfer_age += delta
	if _transfer_age + 1e-12 < TRANSFER_SECONDS:
		return
	if phase == "extract":
		var portal := _outgoing_portal()
		var destination: String = {"P-01":"R1", "P-02":"R4", "P-03":"ACCESS"}[portal]
		var shot_delay := maxf(0.0, session._next_shot - session.logic_seconds)
		if not super.transition(destination):
			phase = "clear" if portal == "P-03" else "passage"
			session.suspend_controls(false)
			_event("transfer_failed", {"portal":portal, "reason":last_error})
			return
		if portal == "P-02":
			_skip_checkpoint("CP-02")
		elif portal == "P-03":
			session._next_shot = shot_delay
		phase = "reconstruct"
		_transfer_age = 0.0
		_sealed_entries.clear()
		closed_gates.clear()
		_refresh_gates()
		session.room.sync_space(session.grid, session.logic_seconds)
		session.suspend_controls(true)
		_event("transfer_arrival", {"portal":portal, "room":destination})
	else:
		phase = "boundary" if session.card == &"ACCESS" else "prepare"
		session.suspend_controls(false)
		_event("control_restored", {"room":str(session.card)})
		if phase == "boundary":
			_event("core_access_ready", {"room":"ACCESS"})


func pause() -> bool:
	return false if phase in ["extract", "reconstruct", "boss_intro"] else super.pause()


func cancel() -> void:
	super.cancel()
	if phase == "story":
		session.suspend_controls(true)


func hint() -> String:
	match phase:
		"story":
			return "中央支持异常 · 通信失败\nCLEANER 将转入紧急独立执行。按 E 接管控制。"
		"extract": return _outgoing_portal() + "  ·  正在抽离"
		"reconstruct": return session.room.sector + " SECTOR  ·  正在重组"
		"boundary":
			return "CP-BOSS 已记录  ·  向北进入核心战场" if session.grid.access_ready("B") else "CORE ACCESS  ·  靠近中央 CP-BOSS，按 E 修复并记录"
		"boss_intro": return "PANDA CORE  ·  核心激活中"
		"victory": return "最终感染根已解除"
		"error": return last_error
		"clear":
			if session.card == &"R6":
				return "防线已突破  ·  前往北侧 P-03，按 E 传输至 CORE ACCESS"
			if session.card == &"R5":
				return "节点守护完成  ·  北侧前往 CP-03；东侧可选容量支线"
			if session.card == &"R5-S":
				match session.grid.function_state("Capacity"):
					"spent": return "容量已扩展  ·  向西原路返回 R5"
					"ready": return "文件 F 已净化  ·  靠近晶体领取容量，或向西返回"
				return "支线清剿完成  ·  净化文件 F 后可靠近晶体扩容，或向西返回"
			return "%s 完成  ·  出口已开放" % session.card
	match session.card:
		&"T1": return "歼灭射手  ·  WASD 移动  /  鼠标瞄准  /  左键射击"
		&"T2": return "歼灭敌群  ·  暖橙 Y 可抵消，深紫 N 须避开。空格闪避，右键净化，安全擦过敌弹可回能。"
		&"STORY":
			if not session.grid.access_ready("P-01"):
				return "到中央 CP-01 按 E 修复并记录。失败后回到最近检查点，此后的进度将回滚。"
			if session.room.get_node("Cleaner").position.distance_to(Area.PORTAL_POINT) <= 1.1:
				return "P-01  ·  按 E 单向传输至 DATA SECTOR"
			return "正式查杀已启动  ·  前往北侧 P-01 传输台"
		&"R1": return "歼灭敌群并净化文件 A、B、C"
		&"R2": return "歼灭追击者  ·  避开白锥，攻击黑色部位。地面净化可选。"
		&"R3": return "歼灭敌群并同时净化五区中的四区  ·  净化活动源 S 可阻止再感染"
		&"REST":
			return "CP-02 可选记录  ·  北侧 P-02 按 E 单向传输至 PROCESS SECTOR" if session.grid.function_state("CP-02") == "ready" else "北侧 P-02  ·  按 E 单向传输至 PROCESS SECTOR"
		&"R4": return "歼灭复制源、保护核心、射手及已生成的追击者"
		&"R5": return "消灭三波敌人，保护数据节点  ·  可拦截来弹，节点周围可额外回能"
		&"R5-S": return "可选容量支线  ·  消灭两波敌人后可净化 F 并领取容量"
		&"LINK-05":
			return "CP-03 可选记录  ·  向北进入 R6" if session.grid.function_state("CP-03") == "ready" else "向北进入 R6"
		&"R6": return "突破核心防线  ·  解除保护并歼灭敌群，惯性区可净化"
		&"B": return "PANDA CORE  ·  攻击黑色球核，白网期间先摧毁保护核心"
		&"LINK-02", &"LINK-03", &"LINK-04": return "侧舱净化后，受伤时靠近可修复 1 HP"
	return ""
