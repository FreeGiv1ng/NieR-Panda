extends "res://tools/p4_a/deployment_checks.gd"

const Cards := preload("res://scripts/levels/p4_b_cards.gd")
const Pilot := preload("res://tools/p4_f/r6_route.gd")
const CORE := Pilot.SHIELD
const SRC := Pilot.SOURCE
const ROTOR := Pilot.ROTOR
const CHILD := "@copy/R6.S-V01/1"
const G1 := Vector3(8,0,0)
const G2 := Vector3(4,0,1)

# Isolated L shell. Campaign routes additionally verify the continuous M→L
# entry, portal and checkpoint. No fixture shots are used by this pilot.
class Driver:
	var suite
	var s
	func _init(owner):
		suite = owner
		s = suite.s
	func note(kind: String, data: Variant):
		suite.record({"type":kind,"data":data})
	func check(what: String, condition: bool, data: Variant):
		suite.check(condition,what)
		note("assert_observation",data)
		return condition
	func tick(move: Vector2, aim: Vector3, fire: bool, dash: bool, pulse: bool):
		var cleaner = s.room.get_node("Cleaner")
		var pointer: Vector2 = s.room.camera.unproject_position(s.room.to_global(aim))
		var axes := Vector2(signf(move.x) if absf(move.x)>0.28 else 0.0,
				signf(move.y) if absf(move.y)>0.28 else 0.0).normalized()
		cleaner.set_replay_input(axes,pointer,true,fire,dash,pulse)
		s._physics_process(DT)
		var missiles := []
		for shot: Dictionary in s.combat.shots.values():
			missiles.append([shot.id,shot.kind,shot.pos,shot.dir])
		note("pilot",{"at":s.logic_seconds,"input":[axes,pointer,true,fire,dash,pulse],
			"position":cleaner.position,"aim":cleaner.aim_point,"hp":s.combat.hp,
			"energy":s.resources.energy,"shots":missiles,"mission":s.mission.status})

func begin(name_: String, seven := true, reverse := false) -> bool:
	fresh(name_,"R6")
	var spec := Spec.new()
	spec.card = &"R6"
	if not s.replace_room(spec,12345,s.grid,3,5,100,Vector3(0,0,8.4)): return false
	s.set_physics_process(false)
	s.room.get_node("Cleaner").set_replay_enabled(true)
	s.combat.resolved.connect(record)
	s.resources.recorded.connect(func(e):
		var row: Dictionary = e.duplicate()
		row.session_id = "GameSession"
		record({"type":"receipt","receipt":row}))
	var roster := Cards.roster("R6",seven)
	if reverse: roster.reverse()
	return install(roster,Cards.protections("R6"),Cards.sources("R6"),Cards.budget("R6"))

func hit(id: String, time: float, damage := 1) -> void:
	for _i in damage:
		Shots.player(s.combat,s.combat.targets[id].pose.origin+Vector3.UP*0.58,Vector3.RIGHT,time)

func clear_arrows_and_rotor(time: float) -> void:
	hit(ROTOR,time,3)
	for id: String in Pilot.ARROWS:
		hit(id,time)

func edge_cases() -> void:
	for offset: float in [-0.00001,0.0,0.00001]:
		for reverse: bool in [false,true]:
			if not begin("protection "+str(offset)+" reverse "+str(reverse),true,reverse): return
			if reverse: hit(SRC,0.005+offset,5)
			hit(CORE,0.005,5)
			if not reverse: hit(SRC,0.005+offset,5)
			clear_arrows_and_rotor(0.003)
			step(3)
			check(event_count("unprotect")==1 and s.combat.targets[SRC].hp==(5 if offset<0 else 0)
				and (s.mission.status=="success")==(offset>=0),"real ordinary shield death and source independent contacts")
	for offset: float in [-0.001,0.0,0.001]:
		if not begin("source death versus real birth "+str(offset)): return
		clear_arrows_and_rotor(0.001)
		hit(CORE,0.005,5)
		step(187)
		hit(SRC,3.15+offset,5)
		step(4)
		check(s.deployment.room_count==int(offset>0) and s.mission.required.size()==7+int(offset>0) and
			(s.mission.status=="active")==(offset>0),"only an actual earlier birth keeps the gate closed")
		if offset>0:
			hit(CHILD,s.logic_seconds+0.001)
			step(2)
		check(s.mission.status=="success" and s.deployment.pending.is_empty(),"terminal cancels outstanding reservations")
	if not begin("lethal grouped with last necessary hit"): return
	hit(CORE,0.005,5)
	hit(SRC,0.005,5)
	clear_arrows_and_rotor(0.005)
	s.combat.spawn_shot("n",s.room.get_node("Cleaner").position,Vector3.RIGHT,0.005,0,3)
	step(3)
	check(s.combat.hp==0 and s.mission.reason=="player_dead" and not s.grid.access_ready("P-03"),"death precedes simultaneous required clear")
	if not begin("occupied G1 after warning"): return
	clear_arrows_and_rotor(0.001)
	step(121)
	check(s.deployment.pending[CHILD].point==G1 and s.mission.required.size()==7,"G1 warned without enrollment")
	s.room.get_node("Cleaner").position=G1
	step(69)
	check(s.deployment.room_count==0 and event_count("point_lost")==1 and s.deployment.pending[CHILD].point==G2
		and absf(s.deployment.pending[CHILD].due-4.3)<0.000001,"G1 occupied restarts full warning at G2")
	step(69)
	check(s.deployment.room_count==1 and s.combat.targets[CHILD].hp==1 and
		s.combat.targets[CHILD].protector=="" and s.mission.required.has(CHILD),"real alternate-point child consumes one budget and joins roster")
	if not begin("rotor angles and rest window",false): return
	hit(CORE,0.005,5)
	hit(SRC,0.005,5)
	step(201)
	var a = s.deployment.actors[ROTOR]
	var residual: Array = s.combat.shots.values().filter(func(b): return b.get("source_key","")==ROTOR)
	var newest: Array = residual.filter(func(b): return b.volley==11)
	check(a.volley==12 and absf(a.next_fire-5.5)<0.000001 and newest.size()==4
		and newest.map(func(b): return b.kind)==["y","n","y","n"],"twelve real rotating mixed volleys, remaining last fan before rest")
	record({"type":"rest_window","at":s.logic_seconds,"next":a.next_fire,"residual":residual.size(),"last_four":newest.map(func(b): return [b.kind,b.dir])})
	var old: Vector3 = s.room.get_node("Cleaner").position
	s.room.get_node("Cleaner").set_replay_input(Vector2.RIGHT,Vector2.ZERO,false,false,false,false)
	step(100)
	check(a.volley==12 and old.distance_to(s.room.get_node("Cleaner").position)>3,"real lateral movement while rotor holds fire")

func partial_cleanse() -> void:
	if not begin("partial inertia cleanse during zero-copy clear"): return
	var player = s.room.get_node("Cleaner")
	player.position = Vector3(-4,0,8.4)
	player.set_replay_input(Vector2.ZERO,s.room.camera.unproject_position(Vector3.ZERO),true,false,false,true)
	step(1)
	var tiles: int = s.grid.remaining("R6.A").size()
	check(s.grid.infected("R6.A") and tiles>0 and tiles<21 and s.resources.energy<71,
		"paid pulse at the perimeter removes only reachable cells")
	hit(CORE,0.02,5)
	hit(SRC,0.02,5)
	clear_arrows_and_rotor(0.02)
	step(2)
	check(s.grid.access_ready("P-03") and s.grid.remaining("R6.A").size()==tiles and not s.grid.source_active("R6"),
		"partial static inertia is optional and does not regenerate")

func cyclic_contact() -> void:
	if not begin("seven R6 actual WestGun local causal cycle"): return
	# End ordinary protection at the gun's real first scheduled fire time.
	# The artificial positions and white birth recreate the causal overlap.
	step(80)
	var at: float = s.deployment.actors["R6.WestGun"].next_fire
	var muzzle: Vector3 = s.combat.targets["R6.WestGun"].point
	var runner: Dictionary = s.combat.targets["R6.WestChaser"]
	runner.point = muzzle + Vector3.RIGHT*0.85
	runner.pose = Transform3D(Basis.IDENTITY,runner.point)
	runner.next_pose = runner.pose
	s.room.get_node("Cleaner").position = muzzle + Vector3.RIGHT*1.67
	s.combat.hp = 1
	s.combat.protected_until = at
	var white := Shots.player(s.combat,muzzle+Vector3.RIGHT*0.45+Vector3.UP*0.58,Vector3.RIGHT,at)
	record({"type":"cyclic_inputs","muzzle":muzzle,"runner":runner.point,"player":s.room.get_node("Cleaner").position,
		"hp":s.combat.hp,"ordinary_protection_until":at,"white":white})
	step(2)
	var death_i := -1
	var volley_i := -1
	for i in events.size():
		var e: Dictionary = events[i]
		if e.type=="target_death" and e.target=="R6.WestChaser" and absf(e.time-at)<0.000001:
			death_i=i
		if e.type=="shot" and e.kind=="y" and e.position.is_equal_approx(muzzle+Vector3.UP*0.58) and absf(e.time-at)<0.000001:
			volley_i=i
	check(death_i>=0 and volley_i>death_i and s.combat.hp==1 and s.mission.status=="active",
		"DEC-119 only affected WestGun waits for real body death, then fires at its due time")

func run() -> void:
	var dest := OS.get_cmdline_user_args()[0]
	trace=FileAccess.open(dest.path_join("events.jsonl"),FileAccess.WRITE)
	edge_cases()
	partial_cleanse()
	cyclic_contact()
	for seven: bool in [false,true]:
		for copies in 3:
			if not begin("3HP pilot %s copies %s"%[seven,copies],seven): continue
			var pilot := Driver.new(self)
			await Pilot.fight(pilot,copies,copies==1)
	s.stop()
	s.free()
	trace.close()
	var f := FileAccess.open(dest.path_join("results.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"engine":Engine.get_version_info().string,"checks":checks,"failed":failures},"  ",true,true))
	f.close()
	print("R6: ",checks.size()," assertions, ",failures," failed")
	quit(int(failures>0))
