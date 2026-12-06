extends SceneTree

## Programmed boundary conditions, with real room instances and swept shots.
const Session := preload("res://scripts/core/game_session.gd")
const Spec := preload("res://scripts/world/room_spec.gd")
const Shots := preload("res://tools/p3_c/fixture_shots.gd")
const DT := 1.0/60.0
var s: Session
var label: String
var trace: FileAccess
var checks := []
var failures := 0
var events := []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var dest := OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(dest+"/deployment-events.jsonl",FileAccess.WRITE)
	if trace == null:
		quit(2)
		return
	initial_and_wave()
	budgets()
	objective_cases()
	protection()
	s.stop()
	s.free()
	trace.close()
	var file := FileAccess.open(dest+"/deployment-results.json",FileAccess.WRITE)
	file.store_line(JSON.stringify({"engine":Engine.get_version_info().string,"step_seconds":DT,
			"checks":checks,"failed":failures},"  ",true,true))
	file.close()
	print("P4-A deployment: ",checks.size()," checks, ",failures," failures")
	quit(1 if failures else 0)


func fresh(scenario: String, card := "R4") -> void:
	if s:
		s.stop()
		s.free()
	label = scenario
	events.clear()
	s = Session.new()
	root.add_child(s)
	var spec := Spec.new()
	spec.card = card
	s.start(spec,12345)
	s.set_physics_process(false)
	s.combat.resolved.connect(record)


func record(event: Dictionary) -> void:
	events.append(event)
	trace.store_line(JSON.stringify({"case":label,"event":event},"",true,true))


func check(value: bool, what: String) -> void:
	checks.append({"case":label,"assertion":what,"passed":value})
	if not value:
		print("FAIL ",label," ",what)
		failures += 1


func row(key: String, kind: String, x: float, z: float, hp := 1) -> Dictionary:
	return {"key":key,"kind":kind,"point":Vector3(x,0,z),"overrides":{"hp":hp}}


func install(initial: Array, links := {}, sources := {}, budget := 2) -> bool:
	var ok := s.deploy_enemies(initial,links,sources,budget)
	check(ok,"initial roster installed")
	if ok:
		s.deployment.changed.connect(record)
		record({"type":"installed","snapshot":s.deployment.snapshot(),"required":s.mission.required.duplicate()})
	return ok


func step(n: int) -> void:
	for _i in n:
		s._physics_process(DT)
	record({"type":"observed","at":s.logic_seconds,"state":s.mission.status,
			"copy_and_wave":s.deployment.snapshot(),"required":s.mission.required.duplicate()})


func event_count(type: String) -> int:
	return events.filter(func(e): return e.type == type).size()


func shot(key: String, at: float) -> int:
	var p: Vector3 = s.combat.targets[key].pose.origin
	return Shots.player(s.combat,p+Vector3.UP*0.58,Vector3.RIGHT,at,16,20)


func initial_and_wave() -> void:
	fresh("A07 initial validation and point loss")
	var player: Vector3 = s.room.get_node("Cleaner").position
	var core := row("source","S-V01",-5,-3)
	check(not s.deploy_enemies([core,row("source","N04",2,0)]),"duplicate stable identity refused")
	check(not s.deploy_enemies([core,row("overlap","N04",-5,-3)]),"initial pair occupancy refused")
	check(not s.deploy_enemies([core,row("wall","N04",10,0)]),"room edge refused")
	check(not s.deploy_enemies([core,row("player","N04",player.x,player.z)]),"occupied initial point refused")
	check(s.combat.targets.is_empty() and s.mission.required.is_empty() and not s.mission.roster_sealed,"failed installations leave roster untouched")
	core.points = [player,core.point]
	if not install([core]):
		return
	var d = s.deployment
	var wall := {"polygon":PackedVector2Array([Vector2(-2,-1),Vector2(0,-1),Vector2(0,1),Vector2(-2,1)])}
	s.combat.walls.append(wall)
	check(not d.safe_point(Vector3(0.4,0,0),0.5,player),"interior wall polygon footprint excluded")
	s.combat.walls.pop_back()
	check(not d.safe_point(Vector3(-4.3,0,-3),0.5,player),"live model envelope excluded")
	var a := Vector3(3,0,-2)
	var b := Vector3(-1,0,-2)
	var wave := row("wave","N04",0,0)
	check(d.request_wave(wave,[a,b],0.0,0.2,1.0),"bounded wave accepted")
	check(not d.request_wave(wave,[b],0.0,0.2,1.0),"duplicate wave refused")
	step(2)
	check(d.pending.wave.state == "warning" and d.pending.wave.point == a and not s.combat.targets.has("wave") and not s.mission.required.has("wave"),"first warning independent of target and enrollment")
	s.room.get_node("Cleaner").position = a
	step(12)
	check(d.pending.wave.point == b and event_count("point_lost") == 1 and not s.combat.targets.has("wave"),"occupied activation point triggers full warning at alternative")
	step(12)
	check(s.combat.targets.has("wave") and s.mission.required.has("wave") and d.pending.is_empty(),"alternate safely activates and enrolls once")
	var unavailable := row("absent","N01",0,0)
	check(d.request_wave(unavailable,[Vector3(20,0,0)],s.logic_seconds,0.1,0.3),"unavailable point queues once")
	step(32)
	check(event_count("waiting") > 0 and event_count("cancelled") == 1 and not s.mission.required.has("absent") and not d.cancel("absent",s.logic_seconds),"expired request cancels once")
	fresh("A07 future wave and inclusive latest warning")
	if install([row("core","S-V02",-5,-3)]):
		var w := row("scheduled","N01",0,0)
		var point: Vector3 = s.room.get_node("Cleaner").position
		check(not s.deployment.request_wave(w,[point],0.2,1e-200,0.28),"reject non-advancing telegraph duration")
		s.deployment.request_wave(w,[point],0.2,0.1,0.28)
		step(8)
		check(s.deployment.pending.scheduled.state == "reserved" and event_count("warning") == 0,"future request never warns prematurely")
		step(20)
		check(s.deployment.pending.scheduled.state == "waiting","wait persists to final partial retry interval")
		s.room.get_node("Cleaner").position = Vector3(-6,0,5)
		step(2)
		check(s.deployment.pending.scheduled.state == "warning" and is_equal_approx(s.deployment.pending.scheduled.due,0.58),"fresh warning may start exactly at inclusive deadline")
		step(8)
		check(s.combat.targets.has("scheduled") and s.mission.required.has("scheduled"),"full warning precedes activation beyond wait limit")
	fresh("A07 guard guardian envelope","R5")
	if install([row("turret","N01",-3,-3)]):
		check(not s.deployment.safe_point(Vector3(0,0,4),0.6,Vector3(-2,0,6)),"existing guard body excluded")
	fresh("A07 activation sees actual substep pose")
	var chaser := row("chaser","N04",0,0)
	chaser.overrides.move_speed = 120.0
	if install([chaser]):
		var moving_point := Vector3(0,0,2.5)
		s.deployment.request_wave(row("dynamic","N01",0,0),[moving_point,b],0.0,0.015,0.3)
		step(1)
		check(event_count("point_lost") == 1 and s.deployment.pending.dynamic.point == b and not s.combat.targets.has("dynamic"),"moving body reached previously clear point within one physics step")


func copy_def(points: Array, total := 2, live := 2) -> Dictionary:
	return {"points":points,"first":0.05,"interval":0.3,"warning":0.13,"total":total,"live":live}


func budgets() -> void:
	fresh("A08 concurrent reservations and caps")
	var a := row("a","S-V01",-5,-3)
	var b := row("b","S-V01",5,-3)
	var sources := {"a":copy_def([Vector3(-4,0,0),Vector3(-4,0,3)],3,1),
			"b":copy_def([Vector3(4,0,0),Vector3(4,0,3)],1,1)}
	if not install([a,b],{},sources,3):
		return
	var d = s.deployment
	step(5)
	check(d.pending.size() == 2 and d.room_count == 0,"independent reservations keep committed count zero")
	var cancelled: String = d.pending.keys()[0]
	check(d.cancel(cancelled,s.logic_seconds) and not d.cancel(cancelled,s.logic_seconds),"cancel releases reservation once")
	step(30)
	check(not d.cancel(cancelled,s.logic_seconds) and d.sources.a.created == 1 and d.sources.b.created == 1 and d.room_count == 2,"reissued copy has fresh identity and both sources commit one")
	step(34)
	check(d.room_count == 2 and d.pending.is_empty(),"live and cumulative caps stop new reservations")
	var first: String = d.sources.a.children.keys()[0]
	shot(first,s.logic_seconds+0.001)
	step(2)
	check(d.sources.a.children.is_empty() and d.sources.a.created == 1 and d.room_count == 2,"child death frees only live slot")
	step(40)
	check(d.room_count == 3 and d.sources.a.created == 2 and d.sources.b.created == 1,"global budget stops a before its own cumulative cap")
	shot(d.sources.a.children.keys()[0],s.logic_seconds+0.001)
	step(40)
	check(d.room_count == 3 and d.pending.is_empty(),"room budget remains exhausted after another death")
	fresh("A08 two sources compete for one room slot")
	if not install([a,b],{},sources,1):
		return
	step(5)
	check(s.deployment.pending.size() == 1,"one concurrent hold at room budget one")
	step(40)
	check(s.deployment.room_count == 1 and event_count("copy_committed") == 1,"one commit across simultaneous sources")
	fresh("A08 no legal points then recovery")
	var blocked := copy_def([Vector3(0,0,6)])
	if not install([a],{},{"a":blocked}):
		return
	step(60)
	check(s.deployment.pending.size() == 1 and s.deployment.room_count == 0 and event_count("reserved") == 1,"occupied point accumulates one wait and no backlog")
	s.room.get_node("Cleaner").position = Vector3(-6,0,5)
	step(30)
	check(s.deployment.room_count == 1 and event_count("warning") == 1,"recovery after a fresh warning produces one birth")
	fresh("A08 two-two-two reference and invalid copy kinds")
	var def := copy_def([Vector3(-4,0,0),Vector3(4,0,0)])
	for forbidden: String in ["S-V01","S-V02","S-V03","B"]:
		var bad := def.duplicate(true)
		bad.child_kind = forbidden
		check(not s.deploy_enemies([a],{},{"a":bad}),"reject child kind "+forbidden)
	if install([a],{},{"a":def}):
		step(65)
		check(s.deployment.sources.a.created == 2 and s.deployment.sources.a.children.size() == 2 and s.deployment.room_count == 2,"reference 2/2/2 yields two living single-generation copies")
		var positions := {}
		for child: String in s.deployment.sources.a.children:
			positions[child] = s.combat.targets[child].point
		shot("a",s.logic_seconds+0.001)
		step(12)
		for child: String in positions:
			check(s.combat.targets[child].hp > 0 and s.combat.targets[child].point.distance_to(positions[child]) > 0.1,"living chaser keeps moving after source death "+child)


func objective_cases() -> void:
	var src := row("a","S-V01",-4,-2)
	var options := {"a":copy_def([Vector3(2,0,-1),Vector3(5,0,-1)])}
	for endpoint in ["earlier","same","later"]:
		fresh("A09 source death "+endpoint+" activation")
		if not install([src],{},options):
			return
		var offset: float = {"earlier":-0.000010,"same":0.0,"later":0.000010}[endpoint]
		shot("a",0.18+offset)
		step(14)
		if endpoint == "later":
			check(s.deployment.room_count == 1 and s.mission.status == "active" and s.mission.required.size() == 2,"already born child keeps required mission active")
			var id: String = s.deployment.sources.a.children.keys()[0]
			shot(id,s.logic_seconds+0.001)
			step(3)
			check(s.mission.status == "success","last actual child completes ordinary mission")
		else:
			check(s.deployment.room_count == 0 and s.deployment.pending.is_empty() and event_count("cancelled") == 1 and s.mission.required.size() == 1,"source death cancels warning before activation")
			check(s.mission.status == "success","early source kill completes ordinary mission")
		check(not s.deployment.request_wave(row("after","N01",0,0),[Vector3.ZERO],s.logic_seconds),"terminal rejects new wave")
		step(30)
		check(event_count("copy_committed") == (1 if endpoint == "later" else 0),"post-terminal stays quiet")
	fresh("A09 optional child and queued wave on terminal")
	var optional := copy_def([Vector3(3,0,0)])
	optional.required = false
	var core := row("extra_core","S-V02",5,-4)
	var protected := row("extra_turret","N01",0,-3)
	core.required = false
	protected.required = false
	if install([src,core,protected],{"extra_turret":"extra_core"},{"a":optional}):
		step(13)
		check(s.deployment.room_count == 1 and s.mission.required.keys() == ["a"],"optional child registered without enrollment")
		var child: String = s.deployment.sources.a.children.keys()[0]
		var old_views := [weakref(s.deployment.actors[child]),weakref(s.deployment.actors.extra_core),
				weakref(s.deployment.actors.extra_turret.view)]
		var wave := row("future","N01",3,3)
		s.deployment.request_wave(wave,[wave.point],s.logic_seconds+2.0,1.0,2.5)
		shot("a",s.logic_seconds+0.001)
		step(3)
		check(s.mission.status == "success" and s.deployment.pending.is_empty() and not s.combat.targets.has("future"),"optional child does not delay success and future wave exits")
		check(old_views.all(func(ref): return ref.get_ref()==null) and event_count("retired")==3,
				"success releases live child, core, protected actor and its relation visuals")
		check(s.deployment.sources.a.children.is_empty() and s.deployment.room_count == 1 and
				s.combat.targets[child].hp > 0 and s.combat.targets.extra_core.hp == 1 and
				s.mission.required.keys() == ["a"] and event_count("target_death") == 1,
				"retirement preserves HP and cumulative count without fabricated kills")
		step(70)
		check(event_count("retired")==3 and s.combat.shots.is_empty() and s.deployment.next_due()==INF,
				"retired optional actors cannot resume fire, replication or visual links")


func protection() -> void:
	var a := row("a","S-V02",-4,-2)
	var b := row("b","S-V02",4,-2)
	var unit := row("unit","N02",0,0,3)
	var shield := row("shield","N04-S",-4,2)
	fresh("A10 illegal protection graphs")
	for edges: Dictionary in [{"a":"a"},{"a":"b","b":"a"},{"unit":"a","a":"b"},{"unit":["a","b"]},{"shield":"a"},{"unit":"missing"},{"a":"unit"}]:
		check(not s.deploy_enemies([a,b,unit,shield],edges),"refused "+str(edges))
	check(s.combat.targets.is_empty() and s.mission.required.is_empty(),"invalid graph has no partial installation")
	for offset: float in [-0.00001,0.0,0.00001]:
		for reverse: bool in [false,true]:
			fresh("A10 hit offset %s reverse %s" % [offset,reverse])
			var core: String = "z" if reverse else "a"
			var target: String = "a" if reverse else "z"
			var k := row(core,"S-V02",-4,-2)
			var u := row(target,"N02",0,0,3)
			var q := row("second","N01",4,2)
			var edges := {}
			edges[target] = core
			edges.second = core
			if not install([q,u,k] if reverse else [k,u,q],edges):
				return
			s.combat.request_pulse(0.001,Vector3(-3,0,-1))
			step(1)
			check(s.combat.targets[core].hp == 1 and s.combat.targets[target].protector == core and s.combat.targets.second.protector == core,"pulse inside core leaves one-to-many relation live")
			var t: float = s.logic_seconds + 0.004
			if reverse: shot(core,t)
			# Start actual finite projectiles inside ordinary circular targets to isolate timestamps.
			var u_pos: Vector3 = s.combat.targets[target].pose.origin + Vector3.UP*0.58
			Shots.player(s.combat,u_pos,Vector3.RIGHT,t+offset)
			if not reverse: shot(core,t)
			step(2)
			check(s.combat.targets[core].hp == 0 and s.combat.targets[target].hp == (3 if offset < 0 else 2),"DEC-055 target damage follows independent death time")
			check(event_count("unprotect") == 2 and s.combat.shots.is_empty(),"two links released and both projectiles exited")
			step(3)
			check(s.combat.targets[target].hp == (3 if offset < 0 else 2),"intercepted or consumed shot never restored")
