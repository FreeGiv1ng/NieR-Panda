extends "res://tools/p4_a/r01_boundaries.gd"

var initial_states := []
var last_captured := ""
var resource_events := []


func capture_initial() -> void:
	var targets := {}
	for key: String in session.combat.targets:
		var target: Dictionary = session.combat.targets[key]
		var actor = session.deployment.actors[key]
		targets[key] = {"point":target.point,"pose":target.pose,"next_pose":target.next_pose,"hp":target.hp,
				"kind":actor.kind,"config":actor.cfg.duplicate(true),"due":actor.next_fire,
				"protector":target.protector,"protection":target.protection}
		targets[key].config.model = actor.cfg.model.resource_path
	var shots := {}
	for id: int in session.combat.shots:
		var shot: Dictionary = session.combat.shots[id].duplicate()
		shot.view = {"class":shot.view.get_class(),"position":shot.view.position,"rotation":shot.view.rotation}
		shots[id] = shot
	initial_states.append({"scenario":scenario,"time":session.logic_seconds,
			"player_point":session.room.get_node("Cleaner").position,"hp":session.combat.hp,
			"protected_until":session.combat.protected_until,"dash_until":session.combat.dash_until,
			"room":session.card,"seed":session.initial_seed,"step":session.physics_step,
			"deployment":session.deployment.snapshot(),
			"mission_state":session.mission.export_state(session.logic_seconds),"grid":session.grid.snapshot(),
			"queued_at_start":session.combat._queue.duplicate(true),"energy":session.resources.energy,"mission":session.mission.status,"required":session.mission.required.keys(),
			"targets":targets,"shots":shots})


func shooter(key: String, point: Vector3, at: float, health := 2, pattern := "Y") -> Dictionary:
	return {"key":key,"kind":"N01","point":point,"overrides":{"hp":health,"first":at,"pattern":pattern}}


func recipient(key: String, point: Vector3, health := 8) -> Dictionary:
	return {"key":key,"kind":"S-V02","point":point,"overrides":{"hp":health}}


func setup_runner(runner: String, at: float) -> void:
	session.room.get_node("Cleaner").position = POINT + Vector3.RIGHT * 1.67
	move_body(runner,POINT + Vector3.RIGHT * 0.85)
	session.combat.hp = 1
	session.combat.protected_until = at


func tick() -> void:
	if last_captured != scenario:
		last_captured = scenario
		capture_initial()
		session.resources.recorded.connect(func(row):
			resource_events.append([scenario,row.duplicate(true)]))
	super.tick()


func event_at(kind: String, field: String, value: Variant) -> int:
	for i in events.size():
		var row: Array = events[i]
		if row[0] == scenario and row[1].type == kind and row[1].get(field) == value:
			return i
	return -1


func frozen_terminal(pattern: String, until: float, delta: float) -> void:
	dependency_trial(pattern,until,delta)
	var dies := delta < 0
	var intercepts := pattern == "Y" and (until > FIRE or dies)
	var orb := fired(pattern.to_lower(), FIRE+delta, POINT+Vector3.UP*0.58)
	check("exactly one real volley at due time",orb > 0 and count_event("shot","kind",pattern.to_lower()) == 1)
	check("white goes to the frozen recipient",count_event("cancel") == int(intercepts) and cancel_has(1,orb) == intercepts
			and (event_at("target_hit","id",1) >= 0) == (not intercepts))
	check("pursuer survival and death receipt",session.combat.targets.a_runner.hp == int(intercepts)
			and count_event("target_death","target","a_runner") == int(not intercepts))
	check("actual player life and terminal",session.combat.hp == int(not dies)
			and session.mission.status == ("failure" if dies else "active") and count_event("death") == int(dies))
	check("leftover IDs",session.combat.shots.keys() == ([] if intercepts else [orb]))
	if dies:
		check("death precisely at immunity end",session.mission.terminal_at == FIRE and session.combat.failed_at == FIRE)
	if pattern == "Y" and delta == 0 and until == FIRE:
		check("associated shot follows death at the same absolute time",
				event_at("shot","id",orb) > event_at("target_death","target","a_runner"))


const FAR := Vector3(3,0,3)


func local_case(mode := "single", reverse := false, at := FIRE) -> void:
	var source := "z" if reverse else "x"
	var remote := "x" if reverse else "z"
	var runner := "a_body" if reverse else "a_runner"
	var peer := "0_unit" if reverse else "0_peer"
	var roster := [shooter(source,POINT,at),{"key":runner,"kind":"N04","point":Vector3(-6,0,2),"overrides":{"hp":1}},
			shooter(remote,CHILD,at),recipient(peer,Vector3(6,0,2))]
	var shields := {}
	match mode:
		"multiple","chain","competition":
			roster.append(shooter("q_other",FAR,at,1 if mode == "chain" else 2))
			if mode == "multiple":
				roster.append(recipient("0_second_peer",Vector3(7,0,-4)))
		"joint","substitute":
			roster.append(shooter("w_partner",FAR,at))
		"core":
			roster.append(recipient("0_core",FAR,1))
			shields[runner] = "0_core"
		"protected remote":
			roster.append(recipient("0_core",FAR))
			shields[remote] = "0_core"
			roster[2].overrides.hp = 1
	if reverse:
		roster.reverse()
	install("local / %s / reverse %s / %.12f" % [mode,reverse,at],&"R4",roster,shields)
	setup_runner(runner,at)
	move_body(peer,CHILD+Vector3.RIGHT*0.8)
	var aim := POINT+Vector3.RIGHT*0.45
	var remote_muzzle := CHILD
	var second_muzzle := FAR
	match mode:
		"core":
			var district := POINT + Vector3.BACK*5
			move_body("0_core",POINT + Vector3.RIGHT*0.8)
			move_body(runner,district + Vector3.RIGHT*0.85)
			session.room.get_node("Cleaner").position = district + Vector3.RIGHT*1.67
			bullet(district + Vector3.RIGHT*0.45,at)
		"multiple":
			move_body("0_second_peer",FAR+Vector3.RIGHT*0.8)
		"chain":
			remote_muzzle = CHILD-Vector3.RIGHT*0.90
			second_muzzle = CHILD
			move_body(remote,remote_muzzle)
			move_body("q_other",second_muzzle)
		"joint","substitute":
			move_body("w_partner",POINT)
		"competition":
			second_muzzle = CHILD
			move_body("q_other",CHILD)
		"pulse":
			session.combat.request_pulse(at,POINT)
		"miss":
			aim = POINT+Vector3.RIGHT*0.95
	var attack := bullet(aim,at)
	var extra := 0
	var lethal_remote := 0
	if mode in ["joint","only one"]:
		extra = bullet(aim,at)
	if mode == "chain":
		lethal_remote = bullet(CHILD-Vector3.RIGHT*0.45,at)
	var other := bullet(CHILD+Vector3.RIGHT*0.45,at)
	if mode == "multiple":
		extra = bullet(FAR+Vector3.RIGHT*0.45,at)
	if mode == "protected remote":
		lethal_remote = bullet(CHILD-Vector3.RIGHT*0.45,at)
	tick()
	if at == DT:
		tick()
	var associated := fired("y",at,POINT+Vector3.UP*0.58)
	var remote_y := fired("y",at,remote_muzzle+Vector3.UP*0.58)
	var second := fired("y",at,second_muzzle+Vector3.UP*0.58)
	var death := event_at("target_death","target",runner)
	var real_cycle := mode not in ["pulse","miss","only one"]
	check("runner dies once",session.combat.targets[runner].hp == 0 and count_event("target_death","target",runner)==1)
	check("player survives with active mission",session.combat.hp == 1 and session.mission.status == "active")
	check("associated shooter survives and fires",session.combat.targets[source].hp == 2 and associated > 0)
	if real_cycle:
		check("dependent shot follows actual runner death",event_at("shot","id",associated) > death and not cancel_has(attack,associated))
	if mode == "chain":
		check("independent Y saves second emitter",cancel_has(lethal_remote,remote_y) and session.combat.targets.q_other.hp == 1)
		check("newly surviving emitter protects independent peer",second > 0 and cancel_has(other,second))
	else:
		check("independent white meets real remote Y",remote_y > 0 and cancel_has(other,remote_y))
	check("remote recipient keeps life",session.combat.targets[peer].hp == 8)
	var expected_orbs: Array = [associated]
	match mode:
		"multiple":
			check("second remote intercept",second > 0 and cancel_has(extra,second) and session.combat.targets["0_second_peer"].hp == 8)
			check("both remote interceptions precede associated shot",event_at("cancel","id",extra) >= 0 and event_at("cancel","id",other) >= 0
					and event_at("cancel","id",extra) < event_at("shot","id",associated) and event_at("cancel","id",other) < event_at("shot","id",associated))
		"competition","joint","substitute":
			var local_race := mode != "competition"
			var ids := []
			for row: Array in events:
				var e: Dictionary = row[1]
				if row[0]==scenario and e.type=="shot" and e.kind=="y" and e.position.is_equal_approx((POINT if local_race else CHILD)+Vector3.UP*0.58):
					ids.append(e.id)
			check("two real orbs in contest",ids.size() == 2)
			if ids.size()==2:
				if local_race:
					check("entire causal contest waits",event_at("shot","id",ids[0]) > death and event_at("shot","id",ids[1]) > death)
					expected_orbs = ids
				else:
					check("lower actual Y ID wins",cancel_has(other,mini(ids[0],ids[1])))
					expected_orbs.append(maxi(ids[0],ids[1]))
		"core":
			check("core death unblocks runner",session.combat.targets["0_core"].hp == 0 and event_at("target_death","target","0_core") < death)
		"protected remote":
			check("other hit really blocked",events.any(func(row): return row[0] == scenario and row[1].type == "target_hit" and row[1].id == lethal_remote and row[1].protected) and session.combat.targets[remote].hp == 1)
		"pulse":
			check("pulse clears actual Y",events.any(func(row): return row[0]==scenario and row[1].type=="pulse" and associated in row[1].cleared_ids))
			expected_orbs = []
		"miss":
			check("no candidate overlap lets independent shooter fire normally",event_at("shot","id",associated) < death and not cancel_has(attack,associated))
		"only one":
			check("one of two whites is still lethal",cancel_has(attack,associated) and event_at("target_hit","id",extra) >= 0)
			expected_orbs = []
	expected_orbs.sort()
	var remaining := session.combat.shots.keys()
	remaining.sort()
	check("remaining real shot identities",remaining == expected_orbs)
	observe()


# The nearby B orb can geometrically meet both whites. Its first real
# contest always spends it on the lower white ID, away from the runner.
func overlapping_contests(reverse: bool) -> void:
	var roster := [shooter("x_source",POINT,FIRE),shooter("z_remote",CHILD,FIRE),
			{"key":"a_runner","kind":"N04","point":Vector3(-6,0,2),"overrides":{"hp":1}},
			recipient("0_peer",FAR)]
	if reverse:
		roster.reverse()
	install("overlap with earlier independent contest / reverse %s" % reverse,&"R4",roster)
	setup_runner("a_runner",FIRE)
	var second_muzzle := POINT + Vector3(0.32,0,0.43)
	move_body("z_remote",second_muzzle)
	move_body("0_peer",second_muzzle+Vector3.BACK*0.75)
	var remote_white := bullet(second_muzzle+Vector3.BACK*0.34,FIRE)
	var attack := bullet(POINT+Vector3.RIGHT*0.45,FIRE)
	tick()
	var remote_y := fired("y",FIRE,second_muzzle+Vector3.UP*0.58)
	var associated := fired("y",FIRE,POINT+Vector3.UP*0.58)
	check("lower white actually cancels remote orb",remote_y > 0 and cancel_has(remote_white,remote_y))
	check("earlier contested recipient survives untouched",session.combat.targets["0_peer"].hp == 8)
	check("other white kills runner and cycle shot follows",event_at("target_hit","id",attack) >= 0
			and session.combat.targets.a_runner.hp == 0 and event_at("shot","id",associated) > event_at("target_death","target","a_runner"))
	check("mission remains active and only associated Y remains",session.combat.hp == 1 and session.mission.status == "active"
			and session.combat.shots.keys() == [associated])
	observe()


func cross_round(protected_player: bool, reverse: bool) -> void:
	var roster := [{"key":"x_first","kind":"N02","point":POINT,"overrides":{"count":2,"first":FIRE,"hp":5,"pattern":"Y"}},
			shooter("b_rescued",FAR,FIRE,1),shooter("z_remote",CHILD,FIRE),
			{"key":"a_runner","kind":"N04","point":Vector3(-6,0,2),"overrides":{"hp":1}},
			recipient("0_peer",Vector3(6,0,2))]
	if reverse:
		roster.reverse()
	install("cross-round coalition / protected %s / reverse %s" % [protected_player,reverse],&"R4",roster)
	setup_runner("a_runner",0.5 if protected_player else FIRE)
	var rescued := POINT + Vector3(0.55,0,0.45)
	move_body("b_rescued",rescued)
	move_body("0_peer",CHILD+Vector3.RIGHT*0.80)
	var first_white := bullet(POINT+Vector3.RIGHT*0.45,FIRE)
	var aimed_at_rescued := bullet(POINT+Vector3(0.04,0,0.43),FIRE)
	var second_white := bullet(POINT+Vector3(0.90,0,0.30),FIRE)
	var remote_white := bullet(CHILD+Vector3.RIGHT*0.45,FIRE)
	tick()
	var remote := fired("y",FIRE,CHILD+Vector3.UP*0.58)
	var first := fired("y",FIRE,POINT+Vector3.UP*0.58)
	var next := fired("y",FIRE,rescued+Vector3.UP*0.58)
	check("remote volley always keeps peer intact",cancel_has(remote_white,remote) and session.combat.targets["0_peer"].hp == 8)
	check("player survives and mission is active",session.combat.hp == 1 and session.mission.status == "active")
	if protected_player:
		check("initially healthy volley cancels white one plus attack on rescued shooter",first > 0 and cancel_has(first_white,first) and cancel_has(aimed_at_rescued,first+1))
		check("rescued shooter now cancels second white",next > 0 and cancel_has(second_white,next))
		check("both bodies live with no shots left",session.combat.targets.a_runner.hp == 1 and session.combat.targets.b_rescued.hp == 1 and session.combat.shots.is_empty())
	else:
		var death := event_at("target_death","target","a_runner")
		check("entire terminal-dependent chain waits for deaths",death >= 0 and first > 0 and event_at("shot","id",first) > death
				and next == 0 and session.combat.targets.b_rescued.hp == 0)
		check("existing white shot killed rescued shooter",event_at("target_hit","id",aimed_at_rescued) >= 0 and count_event("target_death","target","b_rescued") == 1)
		check("first shooter's two actual orbs remain",session.combat.shots.keys() == [first,first+1])
	observe()


# The candidate Y touches an incoming core hit but cannot keep that core
# alive: the other white is independent and also individually lethal.
func saturated_core(reverse: bool) -> void:
	var roster := [shooter("x",POINT,FIRE),shooter("z_remote",CHILD,FIRE),
			{"key":"a_runner","kind":"N04","point":Vector3(-6,0,2),"overrides":{"hp":1}},
			recipient("0_core",FAR,1)]
	if reverse:
		roster.reverse()
	install("saturated ordinary core / reverse %s" % reverse,&"R4",roster,{"a_runner":"0_core","x":"0_core"})
	setup_runner("a_runner",FIRE)
	move_body("0_core",CHILD + Vector3.RIGHT*0.8)
	var attack := bullet(POINT+Vector3.RIGHT*0.45,FIRE)
	var diverted := bullet(CHILD+Vector3.RIGHT*0.45,FIRE)
	var decisive := bullet(CHILD+Vector3.RIGHT*1.15,FIRE)
	tick()
	var orb := fired("y",FIRE,CHILD+Vector3.UP*0.58)
	var source_y := fired("y",FIRE,POINT+Vector3.UP*0.58)
	var core_dead := event_at("target_death","target","0_core")
	var runner_dead := event_at("target_death","target","a_runner")
	check("remote Y diverts one potentially lethal white",orb > 0 and cancel_has(diverted,orb))
	check("other white independently kills core",session.combat.targets["0_core"].hp == 0 and events.any(func(row):
		return row[0]==scenario and row[1].type=="target_hit" and row[1].id==decisive and row[1].target=="0_core" and row[1].amount==1))
	check("same-time ordinary release permits actual runner death",core_dead >= 0 and runner_dead > core_dead
			and session.combat.targets.a_runner.hp == 0 and event_at("target_hit","id",attack) > core_dead)
	check("local Y really fires after runner death",event_at("shot","id",source_y) > runner_dead and session.combat.shots.keys() == [source_y])
	check("active mission and surviving player",session.combat.hp == 1 and session.mission.status == "active")
	observe()


# Preserve numeric vector components and complete signals in both runs.
func json_values(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i:
		return [value.x,value.y]
	if value is Vector3:
		return [value.x,value.y,value.z]
	if value is Transform3D:
		return [json_values(value.origin),json_values(value.basis.x),json_values(value.basis.y),json_values(value.basis.z)]
	if value is Array:
		return value.map(json_values)
	if value is Dictionary:
		var result := {}
		for key in value:
			result[key] = json_values(value[key])
		return result
	if value is float and not is_finite(value):
		return str(value)
	return value


func run() -> void:
	session = Session.new()
	root.add_child(session)
	local_case()
	if "repro" not in OS.get_cmdline_user_args():
		for pattern in ["N","Y"]:
			for until in [FIRE,0.5]:
				frozen_terminal(pattern,until,0)
		for delta in [-0.001,0.001]:
			frozen_terminal("Y",FIRE,delta)
		local_case("single",true,DT)
		for swap in [false,true]:
			overlapping_contests(swap)
			saturated_core(swap)
			cross_round(false,swap)
			cross_round(true,swap)
		for mode in ["multiple","chain","competition","joint","substitute","only one","core","protected remote","pulse","miss"]:
			for reverse in [false,true]:
				local_case(mode,reverse)
		for mode in ["hurt protection","dash"]:
			reproduction(mode,FIRE)
		for health in [1,2]:
			newborn(health,DT)
		ordered_danger(0,DT)
		complete_purification(&"R1",FIRE)
	close_observation()
	session.free()
	var failed := checks.filter(func(row): return not row[2])
	var output := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	output.store_string(JSON.stringify(json_values({"checks":checks,"events":events,"initial":initial_states,
			"observations":observations,"resource_events":resource_events,"failed":failed}),"\t",true,true)+"\n")
	output.close()
	print("P4-A-R02 ",checks.size()," checks; failures ",failed)
	quit(int(not failed.is_empty()))
