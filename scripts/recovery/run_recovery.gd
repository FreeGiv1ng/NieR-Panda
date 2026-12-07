extends RefCounted

# Observations for UI and presentation are emitted after their owning state
# transition. A failed disk transaction has no activation or repair event.
signal resolved(kind: StringName, generation: int, at: float, detail: Dictionary)

const Session := preload("res://scripts/core/game_session.gd")
const World := preload("res://scripts/world/infection_world.gd")
const Space := preload("res://scripts/recovery/recovery_space.gd")
const Schema := preload("res://scripts/recovery/checkpoint_schema.gd")
const Store := preload("res://scripts/recovery/checkpoint_store.gd")
const T := preload("res://scripts/combat/tuning.gd")
const ROUTE := ["T1","T2","STORY","R1","LINK-02","R2","LINK-03","R3","REST",
	"R4","LINK-04","R5","LINK-05","R6","ACCESS","B"]
const MARKER := "tutorial-complete-v1"
const START_MARKER := "run-started-v1"

var session: Session
var store: Store
var modal := ""
var last_error := ""
var restore_metrics := {}
var victory_locked := false
var completion_saved := false
var _root: String
var _owned_fingerprint := ""
var _owned_checkpoint := ""
var _decision := ""
var _decision_generation := -1
var _completion_payload := {}
var _missions := {}
var _inherited_capacity := "none"
var _inherited_timed_guard := false
var _teaching_entry := {}
var _writing := false


func _init(owner: Session, slot_directory := "user://checkpoint") -> void:
	session = owner
	_root = slot_directory
	store = Store.new(slot_directory)
	var state := store.read_slot()
	if state.ok and state.state == "empty":
		_owned_fingerprint = state.fingerprint


func slot_info() -> Dictionary:
	return store.read_slot()


# With no checkpoint, an explicitly started run always restarts teaching at
# T1. Keep the authored development entry on profiles that never chose New.
func initial_card(default_card: StringName) -> StringName:
	if _marker_matches("started.flag",START_MARKER) and slot_info().state == "empty":
		return &"T1"
	return default_card


func _reject(reason: String) -> bool:
	last_error = reason
	return false


func _spec(room: String) -> Space:
	var spec := Space.new()
	spec.card = StringName(room)
	return spec


func failure_reason() -> String:
	if session.active():
		if session.combat.failed or session.combat.hp <= 0:
			return "player_dead"
		if session.mission.status == "failure":
			return session.mission.reason
	return ""


func _capture_terminal() -> void:
	if session.mission.status != "success" or session.mission.reason.is_empty():
		return
	# Keep the original guard clock across revisits to the cleared room.
	if session.card in [&"R5",&"R5-S"] and _missions.has(str(session.card)):
		return
	var state := session.mission.export_state(session.logic_seconds)
	if session.card == &"R5":
		state.guard_started_at = session.mission.guard_started_at
	# Completed encounters have no remaining required actors. They restore
	# from their terminal outcome; future rooms start from their own recipe.
	state.required = []
	_missions[str(session.card)] = state


func transition(room: String) -> bool:
	if not session.active() or session._transitioning or modal != "" or victory_locked or failure_reason() != "":
		return _reject("当前无法离开")
	var current := str(session.card)
	var i := ROUTE.find(current)
	var j := ROUTE.find(room)
	if i < 0 or j < 0 or absi(j-i) != 1:
		return _reject("无此连接")
	if j < i:
		if current in ["R1","R4","ACCESS","B"] or session.mission.status == "active" and current in Schema.COMBAT_ROOMS:
			return _reject("无法从此房间回返")
	elif current in Schema.COMBAT_ROOMS and session.grid.room_terminal(current) != "success":
		return _reject("前房任务尚未成功")
	var required_gate: String = {"R1":"P-01","R4":"P-02","R6":"R6","ACCESS":"P-03","B":"B"}.get(room,"")
	if j > i and required_gate != "" and not session.grid.access_ready(required_gate):
		return _reject("门禁尚未开放")
	if current == "T2" and room == "STORY" and not mark_tutorial_completed():
		return false
	_capture_terminal()
	var grid := session.grid
	var spec := _spec(room)
	var cooldown := maxf(0.0, session.resources.pulse_ready - session.logic_seconds)
	var slow_for := maxf(0.0, session.resources.fast_after - session.logic_seconds)
	var ok := session.replace_room(spec,session.initial_seed,grid,session.combat.hp,
		session.combat.max_hp,session.resources.energy,spec.start_position())
	if ok:
		session.resources.pulse_ready = cooldown
		session.resources.fast_after = slow_for
		if _missions.has(room):
			session.mission.restore_state(_missions[room],0.0,{})
		if room in ["T1","T2"]:
			_teaching_entry = grid.snapshot()
	return ok


func acknowledge_story() -> bool:
	if not session.active() or session.card != &"STORY" or not failure_reason().is_empty():
		return false
	session.grid.mark_story_complete()
	return true


func _eligible(id: String) -> bool:
	var point: Array = Schema.POINTS[id]
	if point[0] != str(session.card) or session.grid.function_state(id) != "ready":
		return false
	if id == "CP-01":
		return session.grid.story_complete()
	if point[3] != "" and session.grid.room_terminal(point[3]) != "success":
		return false
	for earlier: String in Schema.POINTS:
		if earlier == id:
			break
		if session.grid.function_state(earlier) not in ["active","skipped"]:
			return false
	return true


func can_checkpoint() -> String:
	if not session.active() or _writing or session._transitioning or modal != "" or victory_locked or failure_reason() != "":
		return ""
	var player := session.room.get_node("Cleaner") as CharacterBody3D
	for id: String in Schema.POINTS:
		if not _eligible(id):
			continue
		var center: Vector3 = Schema.POINTS[id][1]
		# CP-03 lies in a four-cell connector. Both approaches and the far
		# edge remain within reach after a dash crosses the discovery band.
		if id == "CP-03" and absf(player.position.x) <= 1.5 and absf(player.position.z) <= 2.1:
			return id
		if player.position.distance_squared_to(center) <= 1.5 * 1.5:
			return id
	return ""


func preview() -> Dictionary:
	var id := can_checkpoint()
	if id.is_empty():
		return {}
	var old := slot_info()
	var snap: Dictionary = old.snapshot
	_decision = id
	_decision_generation = session.generation
	modal = "checkpoint"
	session.suspend_controls(true)
	return {"id":id,"hp":session.combat.hp,"max_hp":session.combat.max_hp,"after":_after(id),
		"latest":snap.get("checkpoint",""),"record_hp":snap.get("hp",0),"restore_room":snap.get("room",""),
		"optional":id in ["CP-02","CP-03"]}


func _after(id: String) -> int:
	return mini(session.combat.max_hp,session.combat.hp+2) if id in ["CP-02","CP-03"] else session.combat.max_hp


func _valid_choice() -> bool:
	return not _writing and modal == "checkpoint" and _decision_generation == session.generation and _eligible(_decision) and failure_reason().is_empty()


func confirm() -> bool:
	if not _valid_choice():
		return _reject("选择已失效")
	return _write_checkpoint(_decision)


func save_checkpoint() -> bool:
	var id := can_checkpoint()
	if id.is_empty() or session.suspended:
		return _reject("此处无法记录检查点")
	return _write_checkpoint(id)


func _write_checkpoint(id: String) -> bool:
	var before := session.combat.hp
	var hp := _after(id)
	var world := session.grid.snapshot()
	world.checkpoints[id] = "active"
	var candidate := _snapshot(id,hp,T.ENERGY_MAX,world,false)
	_writing = true
	var result := store.write_slot(candidate,_owned_fingerprint)
	if not result.ok:
		_writing = false
		return _reject(result.error)
	_owned_fingerprint = result.fingerprint
	_owned_checkpoint = id
	session.grid.mark_checkpoint(id,"active")
	session.combat.set_life(hp,session.combat.max_hp)
	var resource_sequence := session.resources.checkpoint_reset(id,result.fingerprint,session.logic_seconds,candidate.energy)
	_writing = false
	last_error = ""
	if modal == "checkpoint":
		cancel()
	resolved.emit(&"checkpoint_committed",session.generation,session.logic_seconds,
		{"id":id,"hp":hp,"restored_hp":hp-before,"max_hp":session.combat.max_hp,"energy":session.resources.energy,
		"fingerprint":result.fingerprint,"resource_sequence":resource_sequence})
	return true


func _snapshot(id: String, hp: int, energy: float, world: Dictionary, completed: bool) -> Dictionary:
	var missions := _missions.duplicate(true)
	if missions.has("R5") and missions.R5.has("guard_started_at") and missions.R5.reason == "guard_completed":
		# Version 1 stores the elapsed guard time. Live events use the
		# generation clock. A loaded v1 record is already normalized.
		missions.R5.terminal_at -= missions.R5.guard_started_at
		missions.R5.erase("guard_started_at")
	var candidate := {"version":Schema.VERSION,"config":Schema.CONFIG,"kind":"completed" if completed else "checkpoint",
		"checkpoint":id,"room":Schema.POINTS[id][0],"spawn":Schema.POINTS[id][2],
		"hp":hp,"max_hp":session.combat.max_hp,"seed":session.initial_seed,"energy":energy,
		"world":world,"missions":missions,"completed":completed}
	if session.side_capacity:
		candidate.version = Schema.BRANCH_VERSION
		candidate.config = Schema.BRANCH_CONFIG
		candidate.inherited_capacity = _inherited_capacity
		candidate.inherited_timed_guard = _inherited_timed_guard
	return candidate


func skip() -> bool:
	if not _valid_choice() or _decision not in ["CP-02","CP-03"]:
		return _reject("此节点无法跳过")
	return _skip_checkpoint(_decision)


func _skip_checkpoint(id: String) -> bool:
	if not session.grid.mark_checkpoint(id,"skipped"):
		return false
	if modal == "checkpoint":
		cancel()
	resolved.emit(&"checkpoint_skipped",session.generation,session.logic_seconds,
		{"id":id,"latest":_owned_checkpoint})
	return true


func pause() -> bool:
	if not session.active() or _writing or modal == "checkpoint" or victory_locked:
		return false
	modal = "pause"
	session.suspend_controls(true)
	return true


func cancel() -> void:
	if _writing or victory_locked:
		return
	_decision = ""
	_decision_generation = -1
	modal = ""
	session.suspend_controls(false)


func retry() -> bool:
	if _writing or victory_locked or modal == "checkpoint" or session._transitioning:
		return _reject("当前无法重试")
	if session.active() and session.card in [&"T1",&"T2"] and not failure_reason().is_empty():
		return _retry_tutorial()
	var start := Time.get_ticks_usec()
	var record := slot_info()
	var read_at := Time.get_ticks_usec()
	if not record.ok or record.state != "checkpoint":
		return _reject(record.error if not record.ok else "无可继续的检查点")
	var s: Dictionary = record.snapshot
	var grid := World.new()
	if not grid.restore(s.world):
		return _reject("世界状态无法重建")
	var spec := _spec(s.room)
	var before_build := Time.get_ticks_usec()
	if not session.replace_room(spec,s.seed,grid,s.hp,s.max_hp,s.energy,s.spawn):
		return _reject("房间重建失败")
	var rebuilt := Time.get_ticks_usec()
	_missions = s.missions.duplicate(true)
	_inherited_timed_guard = s.inherited_timed_guard if s.version == Schema.BRANCH_VERSION else s.missions.has("R5")
	if s.version == Schema.BRANCH_VERSION:
		_inherited_capacity = s.inherited_capacity
	elif s.world.spent.has("Capacity"):
		_inherited_capacity = "claimed"
	elif not grid.infected("REST.F"):
		_inherited_capacity = "cleansed"
	else:
		_inherited_capacity = "none"
	_owned_fingerprint = record.fingerprint
	_owned_checkpoint = s.checkpoint
	_teaching_entry = {}
	cancel()
	last_error = ""
	restore_metrics = {"read_validate_us":read_at-start,"prepare_us":before_build-read_at,
		"rebuild_us":rebuilt-before_build,"control_us":Time.get_ticks_usec()-start}
	resolved.emit(&"checkpoint_restored",session.generation,0.0,{"id":s.checkpoint,
		"room":s.room,"hp":s.hp,"max_hp":s.max_hp,"energy":s.energy})
	return true


func _retry_tutorial() -> bool:
	var grid := World.new()
	if not _teaching_entry.is_empty() and not grid.restore(_teaching_entry):
		return _reject("教学房初始状态损坏")
	var spec := _spec(str(session.card))
	if not session.replace_room(spec,session.initial_seed,grid,T.BASE_HP,T.BASE_HP,T.ENERGY_MAX,spec.start_position()):
		return false
	cancel()
	return true


func new_game(confirmed: bool, skip_tutorial := false) -> bool:
	if _writing or session._transitioning:
		return false
	var record := slot_info()
	if not record.ok or (record.state != "empty" and not confirmed):
		return _reject("需要确认覆盖有效进度，损坏档须单独处理")
	var spec := _spec("STORY" if skip_tutorial and tutorial_completed() else "T1")
	if not session.is_inside_tree():
		return false
	var prepared := session.prepare_room(spec)
	if prepared == null:
		return _reject("新房间资源无法初始化")
	if not _write_marker("started.flag",START_MARKER):
		prepared.free()
		return _reject("新游戏起点无法登记")
	if record.state != "empty":
		var removed := store.clear_slot(record.fingerprint)
		if not removed.ok:
			prepared.free()
			return _reject(removed.error)
		record = removed
	var grid := World.new()
	if not session.replace_room(spec,session.initial_seed,grid,T.BASE_HP,T.BASE_HP,T.ENERGY_MAX,spec.start_position(),prepared):
		prepared.free()
		return _reject("新会话初始化失败")
	_owned_fingerprint = record.fingerprint
	_owned_checkpoint = ""
	_missions.clear()
	_inherited_capacity = "none"
	_inherited_timed_guard = false
	_completion_payload.clear()
	completion_saved = false
	victory_locked = false
	_teaching_entry = grid.snapshot()
	cancel()
	return true


func tutorial_completed() -> bool:
	return _marker_matches("tutorial.flag",MARKER)


func _marker_matches(name: String, value: String) -> bool:
	var path := _root.path_join(name)
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path,FileAccess.READ)
	return file != null and file.get_length() == value.length() and file.get_as_text() == value


func mark_tutorial_completed() -> bool:
	if not session.active() or session.card != &"T2" or session.grid.room_terminal("T2") != "success":
		return false
	return _write_marker("tutorial.flag",MARKER)


func _write_marker(name: String, value: String) -> bool:
	if _marker_matches(name,value):
		return true
	var dir := ProjectSettings.globalize_path(_root)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return _reject("标记目录无法创建")
	var candidate := dir.path_join(name + "." + Crypto.new().generate_random_bytes(16).hex_encode())
	var file := FileAccess.open(candidate,FileAccess.WRITE)
	if file == null:
		return _reject("标记写入失败")
	var wrote := file.store_string(value)
	file.close()
	if not wrote or FileAccess.get_file_as_string(candidate) != value:
		DirAccess.remove_absolute(candidate)
		return _reject("标记校验失败")
	if DirAccess.rename_absolute(candidate,dir.path_join(name)) != OK:
		DirAccess.remove_absolute(candidate)
	return _marker_matches(name,value)


# Called by the generation's victory adjudicator after its final tie group.
# The production B encounter owns its adjudicator for this generation.
func accept_victory(generation: int, authority: Callable) -> bool:
	if victory_locked or _writing or not session.active() or session.card != &"B" or generation != session.generation:
		return false
	if session.grid.function_state("CP-BOSS") != "active" or not failure_reason().is_empty() or not authority.is_valid() or not is_same(authority.call(),true):
		return false
	# Flush the last right-edge tie before locking. Disk availability cannot
	# revoke an earned victory; publication is a separately retryable action.
	session.combat.settle_before_requests(session.logic_seconds + 2.0 * T.TIME_EPS)
	if _owned_checkpoint != "CP-BOSS" or not failure_reason().is_empty():
		return false
	victory_locked = true
	session.suspend_controls(true)
	session.combat.clear_combat("victory",session.logic_seconds)
	session.resources.close(session.logic_seconds)
	resolved.emit(&"victory_locked",session.generation,session.logic_seconds,{"room":"B"})
	var cleared := session.grid.release_root_after_victory()
	resolved.emit(&"final_root_released",session.generation,session.logic_seconds,cleared)
	_completion_payload = _snapshot("CP-BOSS",session.combat.hp,session.resources.energy,session.grid.snapshot(),true)
	return retry_completion()


func retry_completion() -> bool:
	if not victory_locked or completion_saved or _writing:
		return false
	_writing = true
	var result := store.write_slot(_completion_payload,_owned_fingerprint)
	_writing = false
	if not result.ok:
		return _reject("胜利已成立，重启将恢复战前。 " + str(result.error))
	_owned_fingerprint = result.fingerprint
	completion_saved = true
	last_error = ""
	resolved.emit(&"completion_recorded",session.generation,session.logic_seconds,{"id":"CP-BOSS"})
	return true
