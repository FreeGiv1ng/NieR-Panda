extends SceneTree

const MAIN := preload("res://main.tscn")
const STEP := 1.0 / 60.0
var session
var player
var root_scene: Node
var trace: FileAccess
var report := {"cases":[], "checks":[], "failures":[]}
var requests: Array[Dictionary] = []
var harm: Array[Dictionary] = []
var scenario := ""


func _initialize() -> void:
	run.call_deferred()


func check(label: String, passed: bool) -> void:
	report.checks.append({"case":scenario,"check":label,"passed":passed})
	if not passed:
		report.failures.append(scenario+"/"+label)


func fresh(label: String, mode: int) -> void:
	scenario = label
	session.reset_for_test()
	session.set_physics_process(false)
	player = session.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	player.dash_end_mode = mode
	requests.clear()
	harm.clear()
	session.resources.recorded.connect(func(row):
		if row.kind != "natural":
			requests.append(row.duplicate(true)))
	session.combat.resolved.connect(func(event):
		if event.type == "damage":
			harm.append(event.duplicate(true)))
	await physics_frame


func step(move: Vector2, dash: bool, write := true, inside := true) -> void:
	var target: Vector3 = player.global_position + Vector3.RIGHT*3
	var pixel: Vector2 = session.room.camera.unproject_position(target)
	player.set_replay_input(move, pixel, inside, false, dash)
	var at: float = session.logic_seconds
	session._physics_process(STEP)
	if write:
		var walls := []
		for contact: KinematicCollision3D in player.contacts:
			walls.append(str(contact.get_collider().name))
		trace.store_line(JSON.stringify({"case":scenario, "at":at, "move":move, "pressed":dash,
			"position":player.global_position, "velocity":player.velocity, "real_velocity":player.motion_velocity,
			"dash_until":player.dash_until, "direction":player.dash_direction, "walls":walls,
			"energy":session.resources.energy, "hp":session.combat.hp, "path":player.motion_path}, "", true, true))


func curve(mode: int, pattern: String) -> void:
	await fresh(pattern+"_"+str(mode), mode)
	if pattern in ["same","reverse"]:
		for i in 12:
			step(Vector2.RIGHT,false,false)
	elif pattern == "gate":
		for i in 99:
			step(Vector2.UP,false,false)
	var origin: Vector3 = player.global_position
	var begin: float = session.logic_seconds
	var input := Vector2.ZERO
	match pattern:
		"same", "reverse", "successive": input = Vector2.RIGHT
		"wall_slide": input = Vector2(1,1)
		"gate": input = Vector2.UP
	var direction := Vector3(input.x,0,input.y).normalized() if input != Vector2.ZERO else Vector3.RIGHT
	var path_end := origin
	var split := false
	var hits := []
	var partial_speed := 0.0
	var aligned := true
	var core_seen := false
	var after := Vector3.ZERO
	for i in 26:
		var move := Vector2.LEFT if pattern == "reverse" and i >= 2 else input
		# Press again while executing, hold through the end; successive trial
		# releases then sends one new edge on the first following step.
		var down := i == 0 or (i >= 3 and (pattern != "successive" or i < 10 or i >= 11))
		step(move,down)
		if i < 11:
			aligned = aligned and player.dash_direction.distance_to(direction)<0.0001
		var core := player.get_node_or_null("Model/Center/DashDataCore") as Node3D
		if core != null and core.visible and core.global_position.distance_to(player.global_position + Vector3.UP*0.12)<0.00001:
			core_seen = true
		for contact in player.contacts:
			if not hits.has(str(contact.get_collider().name)):
				hits.append(str(contact.get_collider().name))
		if i == 10:
			for seg: Dictionary in player.motion_path:
				if absf(seg.t1 - 0.8) < 1e-7:
					path_end = seg.to
					split = true
					partial_speed = seg.from.distance_to(seg.to)/(STEP*(seg.t1-seg.t0))
			check("effect restored at exact end step",core != null and not core.visible)
		if i == 15:
			after = player.global_position
	var paid := requests.filter(func(e):return e.kind=="dash" and e.accepted)
	var active_reject := requests.filter(func(e):return e.kind=="dash" and e.reason=="executing")
	check("locked heading and actual extraction core",aligned and core_seen)
	check("one payment per new execution",paid.size()==(2 if pattern=="successive" else 1)
		and paid.all(func(e):return e.actual == -20))
	check("active press rejected, no hold-repeat",active_reject.size()==1)
	check("first execution ends at 0.18 with 80% last dash step",split and absf(session.combat.dash_until-(paid.back().time+0.18))<1e-10)
	match pattern:
		"wall_slide":
			check("south wall slides tangentially",hits.has("WallBarrier") and path_end.z <= 8.071 and path_end.x-origin.x>2.53)
		"gate":
			check("north gate blocks at radius",hits.has("GateBarrier") and absf(path_end.z+8.07)<0.012)
		_:
			check("swept distance 3.6",path_end.distance_to(origin+direction*3.6)<0.00004)
			check("partial step retains 20 cells/s",absf(partial_speed-20)<0.0002)
	check("normal speed cap after last dash",player.velocity.length() <= 7.5001)
	report.cases.append({"case":scenario,"mode":mode,"time":begin,"start":origin,
		"at_0.18":path_end,"at_0.2667":after,"distance":origin.distance_to(path_end),
		"walls":hits,"partial_speed":partial_speed,"requests":requests.duplicate(true)})


func protection_union(previous_damage: bool) -> void:
	await fresh("prior_hurt_then_dash" if previous_damage else "dash_then_continuous_hazard", 0)
	session.combat.add_target("danger",player.global_position,14,5,1)
	if previous_damage:
		for i in 54:
			step(Vector2.ZERO,false)
	var at: float = session.logic_seconds
	for i in 16:
		step(Vector2.RIGHT,i==0)
	var expected := 2 if previous_damage else 1
	check("first vulnerable time after union",harm.size()==expected and absf(harm.back().time-(at+0.18))<1e-7)
	check("one damage per vulnerable instant",session.combat.hp==5-expected)
	report.cases.append({"case":scenario,"dash_begin":at,"damage":harm.duplicate(true),"requests":requests.duplicate(true)})


func input_edges() -> void:
	await fresh("invalid_and_focus_clear",0)
	step(Vector2.ZERO,true,true,false)
	check("no direction rejects the unpaid dash",requests.size()==1 and requests[0].reason=="direction" and player.dash_until < 0)
	step(Vector2.RIGHT,true)
	check("restored pointer with held space cannot start",player.dash_until < 0)
	step(Vector2.ZERO,false)
	step(Vector2.ZERO,true)
	var end: float = player.dash_until
	var before: Vector3 = player.global_position
	# Switch off replay and invoke the same focus notification as Window.
	player.set_replay_enabled(false)
	player._set_focus(false)
	for i in 12:
		session._physics_process(STEP)
	check("focus loss preserves paid dash through original end",end==player.dash_until and absf(player.global_position.distance_to(before)-(3.6-20*STEP))<0.00005)
	var pending: Dictionary = player.take_ability_presses()
	check("focus loss clears movement and pending requests",player.velocity.is_zero_approx() and pending.dash==0 and pending.pulse==0 and pending.dash_headings.is_empty())
	report.cases.append({"case":scenario,"dash_until":end,"requests":requests.duplicate(true)})


func immunity_edge(offset: float, ttl: float, should_hit: bool) -> void:
	await fresh("hazard_birth_%.6f" % offset,0)
	var origin: Vector3 = player.global_position
	# Future birth on the actual unobstructed path. Keep the body still;
	# the earlier probe expires before immunity ends, entirely inside it.
	var position := origin + Vector3.RIGHT*3.6 + Vector3.UP*0.58
	var id: int = session.combat.spawn_shot("n",position,Vector3.RIGHT,offset,0,1,ttl)
	for i in 14:
		step(Vector2.ZERO,i==0)
	var ok := harm.size()==int(should_hit)
	if should_hit:
		ok = ok and absf(harm[0].time-offset)<1e-8
	check("half-open dash immunity with separate birth time",ok)
	report.cases.append({"case":scenario,"born":offset,"life":ttl,"id":id,"damage":harm.duplicate(true)})


func insufficient() -> void:
	await fresh("insufficient_then_hold",0)
	# Economy fixture initial state. Actual session performs every request.
	session.resources.energy = 19.99
	session.combat.add_target("danger",player.global_position,1,5,1)
	var origin: Vector3 = player.global_position
	for i in 5:
		step(Vector2.ZERO,true)
	check("reject makes no dash, immunity, payment or deferred request",
		player.global_position==origin and player.dash_until<0 and harm.size()==1 and
		requests.size()==1 and not requests[0].accepted and requests[0].actual==0 and requests[0].reason=="insufficient")
	step(Vector2.ZERO,false)
	step(Vector2.ZERO,true)
	check("later fresh press buys renewed dash",requests.size()==2 and requests[1].actual==-20)
	report.cases.append({"case":scenario,"requests":requests.duplicate(true),"damage":harm.duplicate(true)})


func use_while_dashing() -> void:
	await fresh("aim_opposes_locked_dash",0)
	var point: Vector2 = session.room.camera.unproject_position(player.global_position+Vector3.LEFT*4)
	player.set_replay_input(Vector2(1,-1),point,true,false,true,false)
	session._physics_process(STEP)
	var before: Vector3 = player.global_position
	player.set_replay_input(Vector2.LEFT,point,true,true,false,true)
	session._physics_process(STEP)
	check("dash remains diagonal while aim and WASD reverse",
		player.dash_direction.distance_to(Vector3(1,0,-1).normalized())<1e-6 and
		player.global_position.distance_to(before+player.dash_direction*20*STEP)<1e-5)
	check("paid pulse and shot available during live dash",
		requests.map(func(r):return r.kind)==["dash","pulse","shot"] and
		requests.all(func(r):return r.accepted) and session.combat.shots.size()==1)
	report.cases.append({"case":scenario,"requests":requests.duplicate(true)})


func run() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(dir+"/curves.jsonl",FileAccess.WRITE)
	root_scene = MAIN.instantiate()
	root.add_child(root_scene)
	session = root_scene.session
	for mode in 3:
		for pattern: String in ["idle_aim","same","reverse","wall_slide","gate","successive"]:
			await curve(mode,pattern)
	await protection_union(false)
	await protection_union(true)
	await input_edges()
	await immunity_edge(.17997, .00001, false)
	await immunity_edge(.18, .01, true)
	await immunity_edge(.18003, .01, true)
	await insufficient()
	await use_while_dashing()
	trace.close()
	var result := FileAccess.open(dir+"/results.json",FileAccess.WRITE)
	result.store_line(JSON.stringify(report,"  ",true,true))
	result.close()
	root_scene.free()
	print("P3-D dash curves ",report.checks.size()," checks; failures=",report.failures)
	quit(0 if report.failures.is_empty() else 1)
