extends "res://tools/p4_a/boundaries.gd"

const FIRE := 0.008
var observations := []


func close_observation() -> void:
	scenario = "teardown / " + scenario
	session.stop()


func start_source(label: String, at: float, pattern := "N") -> void:
	close_observation()
	begin(label,at,true,"N01",{},pattern)


func move_body(key: String, point: Vector3) -> void:
	var pose := Transform3D(Basis.IDENTITY, point)
	var body: Dictionary = session.combat.targets[key]
	body.pose = pose
	body.next_pose = pose
	body.point = point


func observe() -> void:
	var health := {}
	for key in session.combat.targets:
		health[key] = session.combat.targets[key].hp
	var shots := {}
	for id in session.combat.shots:
		var shot: Dictionary = session.combat.shots[id]
		shots[id] = {"kind":shot.kind,"source":shot.get("source_key",""),"born":shot.born}
	observations.append({"scenario":scenario,"hp":session.combat.hp,"status":session.mission.status,
			"protected_until":session.combat.protected_until,"dash_until":session.combat.dash_until,
			"targets":health,"shots":shots,"required":session.mission.required.keys()})


func cancel_has(white: int, orb: int) -> bool:
	for row in events:
		var e: Dictionary = row[1]
		if row[0] == scenario and e.type == "cancel" and e.id == white and e.other == orb:
			return true
	return false


func fired(kind: String, at: float, muzzle := Vector3.INF) -> int:
	for row in events:
		var e: Dictionary = row[1]
		if row[0] == scenario and e.type == "shot" and e.kind == kind and e.time == at and (
				not muzzle.is_finite() or e.position.is_equal_approx(muzzle)):
			return e.id
	return 0


func reproduction(mode: String, at := FIRE) -> void:
	start_source("surviving emitter / " + mode + " / %.12f" % at,at,"Y")
	move_body("anchor", POINT + Vector3.RIGHT * 0.8)
	session.combat.targets.source.hp = 2
	var player := session.room.get_node("Cleaner")
	var player_point: Vector3 = player.position
	var hazard := 0
	if mode == "hurt protection":
		session.combat.spawn_shot("n",player_point,Vector3.RIGHT,0.001,0,4)
	if mode == "dash":
		session.combat.hp = 1
		player.set_replay_input(Vector2.RIGHT,Vector2.ZERO,false,false,true)
	if mode == "cancel" or mode == "pulse":
		session.combat.hp = 1
		hazard = session.combat.spawn_shot("y",player_point,Vector3.RIGHT,at,0,1)
	elif mode != "control":
		hazard = session.combat.spawn_shot("n",player_point,Vector3.RIGHT,at,0,1)
	var white := bullet(POINT + Vector3.RIGHT * 0.45,at)
	var intercept := 0
	if mode == "cancel":
		intercept = bullet(player_point,at)
	if mode == "pulse":
		session.combat.request_pulse(at,player_point)
	tick()
	if at == DT:
		tick()
	var orb := fired("y",at,POINT + Vector3.UP * 0.58)
	check("source survived",session.combat.targets.source.hp == 2)
	check("active mission",session.mission.status == "active")
	if mode in ["hurt protection","dash"]:
		check("1 HP and immune contact",session.combat.hp == 1 and events.any(func(row):
			return row[0] == scenario and row[1].type == "immune" and row[1].id == hazard))
	elif mode == "cancel":
		check("lethal candidate actually cancelled",cancel_has(intercept,hazard) and session.combat.hp == 1)
	elif mode == "pulse":
		check("lethal candidate actually pulsed",session.combat.hp == 1 and events.any(func(row):
			return row[0] == scenario and row[1].type == "pulse" and hazard in row[1].cleared_ids))
	check("new Y cancels the original white",orb > 0 and cancel_has(white,orb))
	check("independent target unharmed",session.combat.targets.anchor.hp == 8)
	check("remaining projectile identities",session.combat.shots.keys() == ([hazard] if mode in ["hurt protection","dash"] else []))
	observe()


func install(label: String, card: StringName, roster: Array, protection := {}) -> void:
	close_observation()
	scenario = label
	var spec := Spec.new()
	spec.card = card
	session.start(spec,917)
	session.set_physics_process(false)
	session.room.get_node("Cleaner").set_replay_enabled(true)
	session.combat.resolved.connect(func(e): events.append([scenario,e.duplicate(true)]))
	check("install",session.deploy_enemies(roster,protection))
	session.deployment.changed.connect(func(e): events.append([scenario,e.duplicate(true)]))


func peer_roster() -> Array:
	return [{"key":"source","kind":"N01","point":POINT,"overrides":{"hp":1,"pattern":"Y","first":FIRE}},
			{"key":"anchor","kind":"S-V02","point":Vector3(-6,0,1)},
			{"key":"core","kind":"S-V02","point":CHILD,"overrides":{"hp":1}}]


func guarded(core_dies: bool, save_core: bool) -> void:
	install("ordinary shield / core hit %s / intercepted %s" % [core_dies,save_core],&"R4",peer_roster(),{"source":"core"})
	move_body("anchor", POINT + Vector3.RIGHT * 0.8)
	var white := bullet(POINT + Vector3.RIGHT * 0.45,FIRE)
	var source_white := bullet(POINT - Vector3.RIGHT * 0.45,FIRE)
	var core_white := 0
	var guard_orb := 0
	if core_dies:
		core_white = bullet(CHILD,FIRE)
		if save_core:
			guard_orb = session.combat.spawn_shot("y",CHILD,Vector3.RIGHT,FIRE,0)
	tick()
	var protected_now := not core_dies or save_core
	check("active mission",session.mission.status == "active")
	check("actual ordinary core health",session.combat.targets.core.hp == int(protected_now))
	check("actual emitter health",session.combat.targets.source.hp == int(protected_now))
	check("one same-time hit on emitter",events.any(func(row):
		var e: Dictionary = row[1]
		return row[0] == scenario and e.type == "target_hit" and e.id == source_white and e.target == "source" and e.protected == protected_now))
	check("peer only takes white when source dies",session.combat.targets.anchor.hp == (8 if protected_now else 7))
	if protected_now:
		check("white cancels the emitter's real Y",events.any(func(row):
			return row[0] == scenario and row[1].type == "cancel" and row[1].id == white and row[1].other != guard_orb))
	else:
		check("dead source stays silent",fired("y",FIRE) == 0)
	if save_core:
		check("actual intercept preserves core",cancel_has(core_white,guard_orb))
	check("no remaining projectile",session.combat.shots.is_empty())
	observe()


func incomplete_purification(card: StringName) -> void:
	var roster := peer_roster()
	roster[0].required = false
	roster[0].overrides.hp = 2
	roster[1].required = false
	install("last required dies / dirty " + card,card,roster)
	move_body("anchor",POINT + Vector3.RIGHT * 0.8)
	var white := bullet(POINT + Vector3.RIGHT * 0.45,FIRE)
	bullet(CHILD,FIRE)
	tick()
	check("sole required enemy dies",session.mission.required.keys() == ["core"] and session.combat.targets.core.hp == 0)
	check("incomplete purification keeps mission active",not session.mission.purification_goal_met() and session.mission.status == "active")
	check("optional emitter still cancels white",cancel_has(white,fired("y",FIRE)) and session.combat.targets.anchor.hp == 8)
	check("no remaining projectile",session.combat.shots.is_empty())
	observe()


func complete_purification(card: StringName, final_pulse: float) -> void:
	var roster := peer_roster()
	roster[0].required = false
	roster[0].overrides.hp = 2
	roster[1].required = false
	install("last required dies / clean %s / last pulse %.4f" % [card,final_pulse],card,roster)
	move_body("anchor",POINT + Vector3.RIGHT * 0.8)
	if card == &"R1":
		session.combat.request_pulse(0.001,Vector3(-4,0,1))
		session.combat.request_pulse(final_pulse,Vector3(5,0,-3))
	else:
		session.combat.request_pulse(0.001,Vector3(0,0,-5))
		session.combat.request_pulse(final_pulse,Vector3(6,0,3))
	bullet(POINT + Vector3.RIGHT * 0.45,FIRE)
	bullet(CHILD,FIRE)
	tick()
	check("all required dead and purification complete",session.combat.targets.core.hp == 0 and session.mission.purification_goal_met())
	check("actual success at last enemy death",session.mission.status == "success" and session.mission.terminal_at == FIRE)
	check("no post-success optional fire",fired("y",FIRE) == 0 and session.combat.shots.is_empty())
	observe()


func cleansed_floor(cleanse: bool) -> void:
	var roster := peer_roster()
	var source := Vector3(3,0,-4)
	roster[0].point = source
	roster[0].overrides.hp = 2
	install("lethal floor / cleansed %s" % cleanse,&"R2",roster)
	move_body("anchor",source + Vector3.RIGHT * 0.8)
	var floor_center := Vector3(-4,0,0)
	session.room.get_node("Cleaner").position = floor_center
	session.combat.hp = 1
	session.combat.protected_until = FIRE
	if cleanse:
		session.combat.request_pulse(FIRE,floor_center)
	var white := bullet(source + Vector3.RIGHT * 0.45,FIRE)
	tick()
	var y := fired("y",FIRE)
	check("player touched real infected ground at start",events.any(func(row):
		return row[0] == scenario and row[1].type == "immune" and row[1].time == 0 and row[1].id == 0))
	if cleanse:
		check("ground actually cleansed",session.grid.is_clean("R2","A"))
		check("no lethal contact after cleanse",session.combat.hp == 1 and session.mission.status == "active")
		check("remote Y participates",y > 0 and cancel_has(white,y) and session.combat.targets.anchor.hp == 8)
	else:
		check("uncleansed contact is actually lethal",not session.grid.is_clean("R2","A") and session.combat.hp == 0 and session.mission.terminal_at == FIRE)
		check("terminal precludes firing",y == 0)
	observe()


func identity_case(reverse: bool) -> void:
	var roster := peer_roster()
	roster[0].overrides.hp = 2
	roster[2] = {"key":"second","kind":"N01","point":CHILD,"overrides":{"hp":2,"pattern":"Y","first":FIRE}}
	if reverse:
		roster.reverse()
	install("two shooters / reverse %s" % reverse,&"R4",roster)
	move_body("anchor",POINT + Vector3.RIGHT * 0.8)
	move_body("second",POINT)
	var white := bullet(POINT + Vector3.RIGHT * 0.45,FIRE)
	tick()
	var ids := []
	for row in events:
		if row[0] == scenario and row[1].type == "shot" and row[1].kind == "y":
			ids.append(row[1].id)
	check("two actual Y identities",ids.size() == 2)
	if ids.size() == 2:
		check("lower orb identity wins",cancel_has(white,mini(ids[0],ids[1])))
		var survivor := maxi(ids[0],ids[1])
		check("only the losing orb remains",session.combat.shots.keys() == [survivor])
		if session.combat.shots.has(survivor):
			check("actual surviving orb owner",session.combat.shots[survivor].source_key == ("source" if reverse else "second"))
	check("independent target unharmed",session.combat.targets.anchor.hp == 8)
	observe()


func second_survivor() -> void:
	var roster := [{"key":"a_threat","kind":"N01","point":POINT,"overrides":{"hp":1,"pattern":"Y","first":FIRE}},
			{"key":"source","kind":"N01","point":CHILD,"overrides":{"hp":2,"pattern":"Y","first":FIRE}},
			{"key":"0_peer","kind":"S-V02","point":Vector3(-6,0,1)}]
	install("one real volley frees second emitter",&"R4",roster)
	move_body("source",POINT - Vector3.RIGHT * 0.90)
	move_body("0_peer",POINT + Vector3.RIGHT * 0.80)
	var lethal := bullet(POINT - Vector3.RIGHT * 0.45,FIRE)
	var tangential := bullet(POINT + Vector3.RIGHT * 0.45,FIRE)
	tick()
	var left_y := 0
	var middle_y := 0
	for row in events:
		var e: Dictionary = row[1]
		if row[0] == scenario and e.type == "shot" and e.kind == "y":
			if e.position.x < POINT.x - 0.5:
				left_y = e.id
			else:
				middle_y = e.id
	check("first real shot intercepts second emitter's lethal white",left_y > 0 and cancel_has(lethal,left_y))
	check("second real shot protects peer",middle_y > 0 and cancel_has(tangential,middle_y))
	check("both sources and peer unharmed",session.combat.targets.a_threat.hp == 1 and session.combat.targets.source.hp == 2 and session.combat.targets["0_peer"].hp == 8)
	check("no remaining projectile",session.combat.shots.is_empty())
	observe()


func independent_body() -> void:
	var roster := peer_roster()
	roster[0].overrides.hp = 2
	roster[2] = {"key":"runner","kind":"N04","point":CHILD,"overrides":{"hp":1}}
	install("independently killed pursuer",&"R4",roster)
	move_body("anchor",POINT + Vector3.RIGHT * 0.80)
	var player_point: Vector3 = session.room.get_node("Cleaner").position
	var runner := player_point + Vector3.RIGHT * 0.80
	move_body("runner",runner)
	session.combat.hp = 1
	session.combat.protected_until = FIRE
	var white := bullet(POINT + Vector3.RIGHT * 0.45,FIRE)
	bullet(runner,FIRE)
	tick()
	check("white kills other dangerous body",session.combat.targets.runner.hp == 0)
	check("1 HP and mission active",session.combat.hp == 1 and session.mission.status == "active")
	check("geometrically independent volley cancels first white",cancel_has(white,fired("y",FIRE)) and session.combat.targets.anchor.hp == 8)
	check("no remaining projectile",session.combat.shots.is_empty())
	observe()


func newborn(hp: int, at: float) -> void:
	start_source("newborn Y / hp %d / %.12f" % [hp,at],0.5)
	check("reserve",session.deployment.request_wave({"key":"newborn","kind":"N01",
			"overrides":{"hp":hp,"first":0.0,"pattern":"Y"}},[CHILD],0,at))
	var white := bullet(CHILD,at)
	tick()
	if at == DT:
		tick()
	var y := fired("y",at)
	check("actual activation",session.combat.targets.has("newborn"))
	if hp == 1:
		check("lethal first overlap precludes volley",y == 0 and session.combat.targets.newborn.hp == 0)
	else:
		check("surviving first overlap adds true first volley",y > 0 and cancel_has(white,y) and session.combat.targets.newborn.hp == hp)
	check("no remaining projectile",session.combat.shots.is_empty())
	observe()


func ordered_danger(offset: float, at: float) -> void:
	start_source("actual death offset %.12f / %.12f" % [offset,at],at,"Y")
	move_body("anchor",POINT + Vector3.RIGHT * 0.8)
	session.combat.targets.source.hp = 2
	session.combat.hp = 1
	var white := bullet(POINT + Vector3.RIGHT * 0.45,at)
	var player_point: Vector3 = session.room.get_node("Cleaner").position
	session.combat.spawn_shot("n",player_point,Vector3.RIGHT,at+offset,0)
	tick()
	tick()
	var y := fired("y",at)
	check("death at exact contact time",session.mission.status == "failure" and absf(session.combat.failed_at-at-offset) < 1e-10)
	check("only a strictly earlier volley fires",(y > 0) == (offset > 0))
	if offset > 0:
		check("earlier actual volley cancels white",cancel_has(white,y))
	check("terminal clears remnants",session.combat.shots.is_empty())
	observe()


func dependency_trial(pattern: String, protected_end: float, offset: float) -> void:
	# Independent controls characterize both causal paths. The simultaneous
	# Y case is a measurement and deliberately supplies no winning policy.
	var label := "conditional terminal / %s / immune to %.3f / fire offset %.3f" % [pattern,protected_end,offset]
	var roster := [{"key":"source","kind":"N01","point":POINT,"overrides":{"hp":2,"first":FIRE+offset,"pattern":pattern}},
			{"key":"a_runner","kind":"N04","point":CHILD,"overrides":{"hp":1}}]
	install(label,&"R4",roster)
	var player := session.room.get_node("Cleaner")
	player.position = POINT + Vector3.RIGHT * 1.67
	move_body("a_runner",POINT + Vector3.RIGHT * 0.85)
	session.combat.hp = 1
	# End an existing ordinary injury-protection interval at the precise time
	# of the white shot, so the runner's sustained real body contact resumes.
	session.combat.protected_until = protected_end
	bullet(POINT + Vector3.RIGHT * 0.45,FIRE)
	tick()
	observe()


func run() -> void:
	session = Session.new()
	root.add_child(session)
	reproduction("control")
	reproduction("hurt protection")
	if "repro" not in OS.get_cmdline_user_args():
		for at in [FIRE,DT]:
			for mode in ["dash","cancel","pulse"]:
				reproduction(mode,at)
			for offset in [-0.001,0.0,0.001]:
				ordered_danger(offset,at)
			for health in [1,2]:
				newborn(health,at)
		reproduction("hurt protection",DT)
		guarded(false,false)
		guarded(true,false)
		guarded(true,true)
		for card: StringName in [&"R1",&"R3"]:
			incomplete_purification(card)
			for final_pulse in [FIRE-0.001,FIRE]:
				complete_purification(card,final_pulse)
		for cleanse: bool in [false,true]:
			cleansed_floor(cleanse)
		for reverse: bool in [false,true]:
			identity_case(reverse)
		second_survivor()
		independent_body()
		for pattern: String in ["N","Y"]:
			for until in [FIRE,0.5]:
				dependency_trial(pattern,until,0)
		for delta in [-0.001,0.001]:
			dependency_trial("Y",FIRE,delta)
	close_observation()
	session.free()
	var failed := checks.filter(func(row): return not row[2])
	var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"events":events,"observations":observations,"failed":failed},"\t",true,true)+"\n")
	file.close()
	print("P4-A-R01 checks=",checks.size()," failures=",failed)
	quit(int(not failed.is_empty()))
