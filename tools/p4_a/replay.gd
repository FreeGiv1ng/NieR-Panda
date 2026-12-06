extends SceneTree

const Lab := preload("res://tools/p4_a/lab.tscn")
const DT := 1.0/60.0
var lab: Node
var s
var trace: FileAccess
var checks := []
var failures := []
var steps := 0
var frames := 0
var phase := ""
var counts := {}
var tool_counts := {}
var outcomes := []
var cancelled_on_retry := false

func _initialize() -> void:
	process_frame.connect(func(): frames += 1)
	run.call_deferred()

# Expand single-precision vector components to JSON numbers before serialization.
func values(v: Variant) -> Variant:
	if v is Vector3: return [v.x,v.y,v.z]
	if v is Vector2 or v is Vector2i: return [v.x,v.y]
	if v is Transform3D: return [values(v.origin),values(v.basis.x),values(v.basis.y),values(v.basis.z)]
	if v is Array: return v.map(values)
	if v is Dictionary:
		var result := {}
		for k in v: result[k] = values(v[k])
		return result
	if v is float and not is_finite(v): return str(v)
	return v

func write(kind: String, row: Variant) -> void:
	trace.store_line(JSON.stringify({"case":phase,"kind":kind,"data":values(row)},"",true,true))

func check(label: String, ok: bool) -> void:
	checks.append([phase,label,ok])
	if not ok:
		failures.append([phase,label])
		print("FAIL ",phase,": ",label)

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	root.push_input(e,true)

func event(e: Dictionary) -> void:
	counts[e.type] = counts.get(e.type,0)+1
	write("combat",e)

func ledger(e: Dictionary) -> void:
	var row := e.duplicate()
	# OS ObjectIDs are process-local. Verify identity before encoding a stable sender.
	if row.session_id != s.get_instance_id(): check("ledger sender",false)
	row.session_id = "GameSession"
	if row.accepted: tool_counts[row.kind] = tool_counts.get(row.kind,0)+1
	write("energy",row)

func start(index: int) -> bool:
	phase = "mode %d" % index
	key(KEY_1+index-1)
	check("keyboard deployment",lab.mode == index)
	if lab.mode != index: return false
	s.set_physics_process(false)
	s.room.get_node("Cleaner").set_replay_enabled(true)
	s.combat.resolved.connect(event)
	s.resources.recorded.connect(ledger)
	s.deployment.changed.connect(func(e):
		write("deployment",e)
		if e.type=="cancelled" and e.reason=="session_exit": cancelled_on_retry = true)
	write("deployed",s.deployment.snapshot())
	check("initial roster sealed",s.mission.roster_sealed and not s.mission.required.is_empty())
	return true

func tick(move: Vector2, aim: Vector3, fire: bool, dash := false, pulse := false) -> void:
	await physics_frame
	var p: Node3D = s.room.get_node("Cleaner")
	var pointer: Vector2 = s.room.camera.unproject_position(aim)
	p.set_replay_input(move,pointer,true,fire,dash,pulse)
	s._physics_process(DT)
	var shots := []
	for shot: Dictionary in s.combat.shots.values():
		var flight := shot.duplicate()
		flight.erase("view")
		shots.append(flight)
	var objects := {}
	for id in s.combat.targets:
		var t: Dictionary = s.combat.targets[id]
		objects[id] = {"pose":t.pose,"hp":t.hp,"next_pose":t.next_pose,"point":t.point,
			"radius":t.radius,"policy":t.policy,"protector":t.protector,"protection":t.protection}
	write("step",{"generation":s.generation,"step":s.physics_step,"at":s.logic_seconds,
		"input":[move,pointer,fire,dash,pulse],"player":[p.position,p.motion_velocity,p.aim_direction,p.motion_path],
		"hp":s.combat.hp,"dash_until":p.dash_until,"immunity_until":s.combat.protected_until,
		"energy":s.resources.energy,"pulse_ready":s.resources.pulse_ready,"shots":shots,"targets":objects,
		"mission":s.mission.export_state(s.logic_seconds),"deployment":s.deployment.snapshot()})
	steps += 1

func pick() -> String:
	var actors: Dictionary = s.combat.targets
	for priority in ["core","source","sniper","rotor","pursuer","shield"]:
		if actors.has(priority) and actors[priority].hp > 0: return priority
	for id in actors:
		if actors[id].hp > 0: return id
	return ""

func play(index: int) -> void:
	if not start(index): return
	var p: Node3D = s.room.get_node("Cleaner")
	var waypoint := 0
	var route := [Vector2(6,4),Vector2(6,-4),Vector2(-6,-4),Vector2(-6,4)]
	if index == 6:
		route = [Vector2(-8,6),Vector2(-8,-6),Vector2(8,-6),Vector2(8,6)]
	var ticks := 0
	for i in 2400:
		if s.mission.status != "active": break
		var id := pick()
		var aim: Vector3 = s.combat.targets[id].point if id else Vector3.ZERO
		var offset: Vector2 = route[waypoint]-Vector2(p.position.x,p.position.z)
		if offset.length()<0.35:
			waypoint = (waypoint+1)%route.size()
		var move := offset.normalized()
		var fire := true
		var dash := false
		var pulse := false
		if index == 3 and id == "shield":
			# A close tangent overtakes the finite turn rate. Adjust orbit radius
			# through movement input, with the mouse still aimed at the black body.
			var away := Vector2(p.position.x-aim.x,p.position.z-aim.z)
			move = (away.orthogonal().normalized() + away.normalized()*clampf(1.6-away.length(),-2,2)).normalized()
		if index == 4 and i < 350: fire = false
		if index == 2 and i < 310: fire = false
		if index == 6:
			dash = i == 14
			pulse = i == 97
		await tick(move,aim,fire,dash,pulse)
		ticks += 1
	check("actual mission completed by player controls",s.mission.status == "success")
	outcomes.append({"mode":index,"ticks":ticks,"status":s.mission.status,"hp":s.combat.hp,
		"required":s.mission.required.keys(),"energy":s.resources.energy})

func release_proof() -> void:
	var old: WeakRef = weakref(s.room)
	var runtime: WeakRef = weakref(s.deployment)
	var account = s.resources
	var gen: int = s.generation
	key(KEY_ESCAPE)
	var state := {"gen":gen,"menu":lab.mode==0,"room_gone":old.get_ref()==null,
		"deployment_gone":runtime.get_ref()==null,"account_closed":not account.active}
	write("release",state)
	check("Esc released room, actors and old account",state.menu and state.room_gone and state.deployment_gone and state.account_closed)

func run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(folder.path_join("trace.jsonl"),FileAccess.WRITE)
	lab = Lab.instantiate()
	root.add_child(lab)
	s = lab.session
	s.lifecycle.connect(func(kind,owner,gen,seq,step,at):
		if owner != s.get_instance_id(): check("lifecycle sender",false)
		write("lifecycle",[kind,"GameSession",gen,seq,step,at]))
	# Arrive on an actual physics boundary before manipulating the session.
	await physics_frame
	check("60 Hz clock",Engine.physics_ticks_per_second==60)
	for index in range(1,7):
		await play(index)
		if lab.mode == index: release_proof()
	if start(4):
		var generation: int = s.generation
		for i in 120:
			await tick(Vector2.ZERO,Vector3(0,0,-2),false)
		check("copy warning is pending before retry",s.deployment.pending.size()==1)
		key(KEY_R)
		check("old reservation cancelled by actual retry",cancelled_on_retry)
		check("R restarted same encounter in new generation",lab.mode==4 and s.generation==generation+1 and s.combat.shots.is_empty())
		release_proof()
	for kind in ["shot","dash","pulse","graze"]:
		check("accepted resource event "+kind,tool_counts.get(kind,0)>0)
	for kind in ["target_death","target_hit","cancel","damage","mission_terminal"]:
		check("formal resolver emitted "+kind,counts.get(kind,0)>0)
	trace.close()
	var result := FileAccess.open(folder.path_join("results.json"),FileAccess.WRITE)
	result.store_line(JSON.stringify({"checks":checks,"failures":failures,"steps":steps,"display_frames":frames,
		"combat":counts,"resources":tool_counts,"encounters":outcomes},"  ",true,true))
	result.close()
	lab.free()
	quit(int(not failures.is_empty()))
