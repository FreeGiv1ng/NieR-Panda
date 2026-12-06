extends SceneTree

const Session := preload("res://scripts/core/game_session.gd")
const Flow := preload("res://scripts/recovery/run_recovery.gd")
const Space := preload("res://scripts/recovery/recovery_space.gd")
const Store := preload("res://scripts/recovery/checkpoint_store.gd")
const DT := 1.0/60
var session := Session.new()
var flow: Flow
var trace: FileAccess
var out: String
var frames := 0
var steps := 0
var checks := []
var failures := []
var cycles := []
var history := []
var last_world := {}
var case_name := ""


class Obstruction extends Store:
	var armed := false
	func _at_boundary(phase: String, path: String) -> void:
		if armed and phase == "create":
			DirAccess.make_dir_absolute(path)


func _initialize() -> void:
	process_frame.connect(func(): frames += 1)
	run.call_deferred()


func ck(label: String, passed: bool) -> void:
	checks.append([case_name,label,passed])
	if not passed:
		failures.append([case_name,label,flow.last_error])
		print("FAIL ", case_name, " ",label," ",flow.last_error)


func record(kind: String, row: Dictionary) -> void:
	trace.store_line(JSON.stringify({"kind":kind,"case":case_name,"data":row},"",true,true))


func on_lifecycle(kind: StringName,_owner: int,gen: int,seq: int,step: int,at: float) -> void:
	history.append([str(kind),gen,seq,step,at])
	if kind == &"session_ready":
		session.combat.resolved.connect(func(event): history.append(event.duplicate(true)))
		session.resources.recorded.connect(func(event):
			var row: Dictionary = event.duplicate(true)
			row.erase("session_id")
			history.append(row))
		session.room.get_node("Cleaner").set_replay_enabled(true)


func tick(move := Vector2.ZERO,pulse := false,dash := false,fire := false) -> void:
	session.set_physics_process(false)
	await physics_frame
	var player := session.room.get_node("Cleaner")
	var pointer: Vector2 = session.room.camera.unproject_position(player.position+Vector3.RIGHT*3)
	player.set_replay_input(move,pointer,true,fire,dash,pulse)
	session._physics_process(DT)
	var shots := []
	for shot: Dictionary in session.combat.shots.values():
		shots.append([shot.id,shot.kind,shot.pos,shot.born,shot.expires,shot.graze_state])
	var row := {"card":session.card,"step":session.physics_step,"at":session.logic_seconds,
		"generation":session.generation,"input":[move,pointer,pulse,dash,fire],"position":player.position,
		"velocity":player.motion_velocity,"aim":player.aim_direction,"path":player.motion_path,
		"hp":session.combat.hp,"max_hp":session.combat.max_hp,"energy":session.resources.energy,
		"shots":shots,"mission":session.mission.status,"integrity":session.mission.integrity,
		"history":history}
	var state := session.grid.snapshot()
	if state != last_world:
		row["world"] = state
		last_world = state
	record("physics",row)
	history = []
	steps += 1


func walk(x: float,z: float) -> void:
	var player := session.room.get_node("Cleaner")
	for i in 480:
		var left := Vector2(x-player.position.x,z-player.position.z)
		if left.length()<0.20:
			await tick()
			return
		await tick(left.normalized())
	ck("reach waypoint "+str(Vector2(x,z)),false)


func cleanse(x: float,z: float) -> void:
	await walk(x,z)
	for i in 240:
		if session.logic_seconds >= session.resources.pulse_ready and session.resources.energy >= 30:
			break
		await tick()
	await tick(Vector2.ZERO,true)
	await tick()


func next(room: String) -> void:
	var hp := session.combat.hp
	var energy := session.resources.energy
	ck("transition "+room,flow.transition(room))
	ck("inherited life/energy "+room,session.combat.hp==hp and absf(session.resources.energy-energy)<0.0001)
	session.set_physics_process(false)


func settle_empty_roster() -> void:
	session.mission.seal_roster()
	await tick()
	await tick()


func open_cp(id: String) -> bool:
	var center := Vector2(0,-2) if id=="CP-02" else Vector2.ZERO
	await walk(center.x,center.y)
	if not prerequisite(id+" legal proximity",flow.can_checkpoint()==id):
		return false
	var preview := flow.preview()
	if not prerequisite(id+" preview",preview.get("id")==id and session.suspended):
		return false
	record("preview",preview)
	return true


func snapshot_event(name: String) -> Dictionary:
	var slot := flow.store.read_slot()
	var row := {"name":name,"slot_state":slot.state,"fingerprint":slot.fingerprint,
		"snapshot":slot.snapshot,"generation":session.generation,"card":session.card,
		"world":session.grid.snapshot(),"hp":session.combat.hp,"max_hp":session.combat.max_hp,
		"energy":session.resources.energy}
	record("transaction",row)
	return row


func through_data() -> void:
	await next("R1")
	session.mission.seal_roster()
	await cleanse(-3,-7.9)
	ck("cross-wall H conditional",session.grid.function_state("H-01")=="conditional")
	await cleanse(-4,1)
	await cleanse(5,-3)
	ck("R1 terminal opens H",session.mission.gate_open() and session.grid.function_state("H-01")=="ready")
	await next("LINK-02")
	var player := session.room.get_node("Cleaner")
	session.combat.spawn_shot("n",player.position,Vector3.RIGHT,session.logic_seconds,0,2)
	await tick()
	await walk(-3,0)
	ck("real damage and H claim",session.combat.hp==4 and session.grid.function_state("H-01")=="spent")
	await next("R2")
	await settle_empty_roster()
	await next("LINK-03")
	await next("R3")
	session.mission.seal_roster()
	await cleanse(0,-5)
	await cleanse(6,3)
	ck("R3 met required percentage",session.mission.gate_open())
	await next("REST")


func take_crystal() -> void:
	await cleanse(-2,0)
	ck("F only cleans file",session.grid.function_state("Capacity")=="ready" and session.combat.max_hp==5)
	await walk(3,0)
	ck("independent crystal taken",session.combat.max_hp==6 and session.grid.function_state("Capacity")=="spent")


func through_process() -> void:
	await next("R4")
	await settle_empty_roster()
	await next("LINK-04")
	await next("R5")


func prerequisite(label: String, ok: bool) -> bool:
	ck(label,ok)
	if not ok:
		var stopped := {"at":label,"error":flow.last_error,
			"storage":flow.store.last_write_failure.duplicate(true)}
		snapshot_event("stopped at "+label)
		record("branch_stopped",stopped)
		finish_chain(stopped)
	return ok


func store_cp(id: String) -> bool:
	if not await open_cp(id):
		return false
	if not prerequisite(id+" committed",flow.confirm()):
		return false
	snapshot_event(id+" saved")
	return true


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(2)
		return
	out = args[0]
	trace = FileAccess.open(out.path_join("trace.jsonl"),FileAccess.WRITE)
	if trace == null:
		quit(3)
		return
	root.add_child(session)
	session.lifecycle.connect(on_lifecycle)
	var spec := Space.new()
	spec.card = "STORY"
	session.start(spec,7103)
	var slot_root := str(args[1]).path_join("isolated_f_chain")
	flow = Flow.new(session,slot_root)
	var media := Obstruction.new(slot_root)
	flow.store = media
	case_name = "mandatory and rollback"
	ck("clean profile",media.read_slot().state=="empty")
	ck("mandatory gate closed",not flow.transition("R1"))
	ck("story access",flow.acknowledge_story())
	if not await open_cp("CP-01"):
		return
	var before_clock := session.logic_seconds
	for i in 5: await tick(Vector2.RIGHT,true,true,true)
	ck("all paused",session.logic_seconds==before_clock and session.combat.shots.is_empty())
	flow.cancel()
	ck("cancel preserves slot",media.read_slot().state=="empty" and not session.grid.access_ready("P-01"))
	session.combat.set_life(2,5)
	session.resources.energy = 24
	for i in 2:
		if not await open_cp("CP-01"):
			return
		var before := snapshot_event("before failure")
		media.armed = true
		ck("real media failure",not flow.confirm())
		media.armed = false
		var after := snapshot_event("after failure")
		for field in ["fingerprint","world","hp","max_hp","energy"]:
			ck("failure preserves "+field,before[field]==after[field])
		flow.cancel()
	if not await store_cp("CP-01"):
		return
	ck("full baseline",session.combat.hp==5 and session.resources.energy==100 and session.grid.access_ready("P-01"))
	case_name = "save before F and guardian failure"
	await through_data()
	if not await open_cp("CP-02"):
		return
	ck("previous actual point",flow.store.read_slot().snapshot.checkpoint=="CP-01")
	flow.cancel()
	session.combat.set_life(1,5)
	if not await store_cp("CP-02"):
		return
	ck("low life record",session.combat.hp==3 and session.combat.max_hp==5)
	await take_crystal()
	await through_process()
	var guard := Vector3(0,0.58,4)
	for i in 6:
		session.combat.spawn_shot("n",guard,Vector3.RIGHT,session.logic_seconds,0,1,1,true,true,"guardian")
	await tick()
	ck("guardian failed while player lives",flow.failure_reason()=="node_destroyed" and session.combat.hp==4)
	var stale = session.resources
	var previous := session.generation
	if not prerequisite("guardian retry",flow.retry()):
		return
	ck("all F fields rolled back",session.card==&"REST" and session.combat.hp==3 and session.combat.max_hp==5 and session.grid.infected("REST.F") and session.grid.function_state("Capacity")=="locked")
	ck("closed account cannot mutate generation",session.generation>previous and not stale.request("pulse",1.0) and session.resources.energy==100)
	await through_process()
	ck("guard fresh deployment",session.mission.integrity==6 and session.mission.deadline==30 and session.combat.shots.is_empty())
	for i in 1802: await tick()
	ck("R5 succeeds on full deadline",session.mission.status=="success" and absf(session.mission.terminal_at-30)<0.000001)
	await next("LINK-05")
	if not await open_cp("CP-03"):
		return
	var old: String = media.read_slot().fingerprint
	if not prerequisite("CP03 explicit skip",flow.skip() and session.grid.access_ready("R6") and media.read_slot().fingerprint==old):
		return
	await next("R6")
	var who := session.room.get_node("Cleaner")
	session.combat.spawn_shot("n",who.position,Vector3.RIGHT,session.logic_seconds,0,6)
	await tick()
	ck("player death distinguished",flow.failure_reason()=="player_dead")
	if not prerequisite("skip restores actual CP02",flow.retry() and session.card==&"REST" and session.combat.hp==3):
		return
	case_name = "F before later save and whole Boss reset"
	await take_crystal()
	await through_process()
	for i in 1802: await tick()
	await next("LINK-05")
	if not await store_cp("CP-03"):
		return
	ck("expanded save",media.read_slot().snapshot.max_hp==6 and media.read_slot().snapshot.world.spent.has("Capacity"))
	await next("R6")
	await settle_empty_roster()
	await next("ACCESS")
	if not await store_cp("CP-BOSS"):
		return
	ck("access full six",session.combat.hp==6)
	for phase in [1,2,3]:
		await next("B")
		# A real room-owned isolated phase resource, no formal Boss encounter.
		session.combat.add_target("stage_fixture_"+str(phase),Vector3(0,0,-2),1,10)
		session.combat.spawn_shot("n",Vector3(8,0,0),Vector3.RIGHT,0,0)
		var old_actor: WeakRef = weakref(session.combat)
		flow.pause()
		if not prerequisite("active retry phase "+str(phase),flow.retry()):
			return
		ck("whole encounter cleared",old_actor.get_ref()==null and session.card==&"ACCESS" and session.room.get_node("Cleaner").position==Vector3(0,0,1.5) and session.combat.targets.is_empty() and session.combat.shots.is_empty())
	for i in 12:
		var old_room: WeakRef = weakref(session.room)
		flow.pause()
		if not prerequisite("repeat restore "+str(i),flow.retry() and old_room.get_ref()==null):
			return
		session.set_physics_process(false)
		await process_frame
		var counts := [int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))]
		cycles.append(counts)
	ck("twelve bounded releases",cycles.all(func(x): return x==cycles[0]))
	await next("B")
	ck("reject old authority",not flow.accept_victory(session.generation-1,func(): return true))
	media.armed = true
	flow.accept_victory(session.generation,func(): return true)
	ck("victory retained after write failure",flow.victory_locked and not flow.completion_saved and media.read_slot().snapshot.checkpoint=="CP-BOSS" and session.grid.is_clean("B","ROOT"))
	var revision := session.grid.revision
	media.armed = false
	if not prerequisite("completion write retry",flow.retry_completion() and flow.completion_saved and media.read_slot().state=="completed" and session.grid.revision==revision):
		return
	ck("complete blocks checkpoint continue",not flow.retry())
	snapshot_event("complete fixture")
	case_name = "new game and teaching"
	ck("new run requires consent",not flow.new_game(false))
	if not prerequisite("new run resets F",flow.new_game(true) and session.card==&"T1" and session.combat.max_hp==5 and session.grid.infected("REST.F") and media.read_slot().state=="empty"):
		return
	await settle_empty_roster()
	await next("T2")
	session.combat.spawn_shot("n",session.room.get_node("Cleaner").position,Vector3.RIGHT,0,0,5)
	await tick()
	if not prerequisite("teaching current room retry",flow.retry() and session.card==&"T2" and session.combat.hp==5 and session.resources.energy==100):
		return
	await settle_empty_roster()
	ck("separate teaching completion",flow.mark_tutorial_completed() and flow.tutorial_completed())
	if not prerequisite("new game keeps teaching",flow.new_game(true,true) and session.card==&"STORY" and flow.tutorial_completed()):
		return
	finish_chain()


func finish_chain(stopped := {}) -> void:
	trace.close()
	var results := {"checks":checks,"failures":failures,"steps":steps,"display_frames":frames,"release":cycles}
	if not stopped.is_empty():
		results["stopped"] = stopped
	var file := FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(results,"\t",true,true))
	file.close()
	session.free()
	print("P3F_CHAIN checks=",checks.size()," failures=",failures.size()," steps=",steps)
	quit(int(not failures.is_empty()))
