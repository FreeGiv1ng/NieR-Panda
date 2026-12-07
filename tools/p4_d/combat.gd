extends "res://tools/p4_a/deployment_checks.gd"

## Directed room-card probes: the fixture sets only starting poses, contact
## timestamps and (in one case) two temporary obstacles. Actual shot, warning,
## activation, roster, movement and terminal events come from the session.
const Cards := preload("res://scripts/levels/p4_b_cards.gd")
const Area := preload("res://scripts/levels/p4_b_space.gd")
const Space := preload("res://scripts/recovery/recovery_space.gd")
const SRC := "R4.S-V01"
const CORE := "R4.S-V02"
const GUN := "R4.N01"
const G1 := Vector3(-7,0,0)
const G2 := Vector3(-3,0,0)
const COPY1 := "@copy/R4.S-V01/1"
const COPY2 := "@copy/R4.S-V01/2"


func begin(name_: String, reverse := false) -> bool:
	if s:
		s.stop()
		s.free()
	s = Session.new()
	s.room_factory = Area.create
	root.add_child(s)
	label = name_
	events.clear()
	var spec := Space.new()
	spec.card = &"R4"
	s.start(spec, 424)
	s.set_physics_process(false)
	s.combat.resolved.connect(record)
	var roster := Cards.roster("R4")
	if reverse:
		roster.reverse()
	return install(roster, Cards.protections("R4"), Cards.sources("R4"), Cards.budget("R4"))


func hit(id: String, at: float, quantity := 1) -> void:
	var p: Vector3 = s.combat.targets[id].pose.origin + Vector3.UP * 0.58
	for _j in quantity:
		Shots.player(s.combat,p,Vector3.RIGHT,at)


func first_event(kind: String, key: String) -> Dictionary:
	for e: Dictionary in events:
		if e.type == kind and e.get("key","") == key:
			return e
	return {}


func blocked_points() -> void:
	if not begin("occupied G1 then safe G2"):
		return
	check(s.mission.required.size() == 3 and s.mission.required.has_all([SRC,CORE,GUN])
		and s.mission.roster_sealed, "three initial identities enrolled and sealed")
	for recipe: Dictionary in Cards.roster("R4"):
		var target: Dictionary = s.combat.targets[recipe.key]
		check(target.point == recipe.point and target.hp == recipe.overrides.hp,
			"real coordinates and HP " + str(recipe.key))
	check(s.combat.targets[GUN].protector == CORE and s.combat.targets[SRC].protector == ""
		and s.combat.targets[CORE].protector == "", "only the shooter has ordinary protection")
	step(109)
	var d = s.deployment
	check(d.pending.has(COPY1) and d.pending[COPY1].state=="warning" and d.pending[COPY1].point==G1
		and is_equal_approx(first_event("warning",COPY1).time,1.8)
		and d._markers[COPY1].is_visible_in_tree() and d._markers[COPY1].get_child_count()>1,
		"full visible marker at G1 starts at first reservation")
	check(d.room_count==0 and not s.mission.required.has(COPY1), "unactivated warning consumes no cumulative count or roster identity")
	s.room.get_node("Cleaner").position = G1
	step(54)
	check(not s.combat.targets.has(COPY1) and event_count("point_lost")==1
		and d.pending[COPY1].point==G2 and d._markers[COPY1].position==G2
		and is_equal_approx(d.pending[COPY1].due,3.6), "occupancy at activation cancels G1 and restarts all 0.9 seconds at G2")
	step(54)
	var born := first_event("activated",COPY1)
	check(born.get("point")==G2 and is_equal_approx(born.get("time",-1.0),3.6)
		and d.room_count==1 and s.mission.required.has(COPY1) and s.combat.targets[COPY1].hp==1
		and s.combat.targets[COPY1].protector=="", "only actual G2 birth enters budget and roster, with one vulnerable HP")
	hit(COPY1,s.logic_seconds+0.001)
	step(2)
	check(s.combat.targets[COPY1].hp==0 and d.room_count==1 and d.sources[SRC].children.is_empty(),
		"one effective hit kills child and only releases live slot")

	if not begin("both G1 and G2 unavailable across multiple periods"):
		return
	# Two test-only collision footprints occupy the legal candidate centres.
	var extra := []
	for p: Vector3 in [G1,G2]:
		var xz := Vector2(p.x,p.z)
		var w := {"polygon":PackedVector2Array([xz+Vector2(-0.2,-0.2),xz+Vector2(0.2,-0.2),
			xz+Vector2(0.2,0.2),xz+Vector2(-0.2,0.2)])}
		s.combat.walls.append(w)
		extra.append(w)
	step(375)
	d = s.deployment
	check(d.pending.size()==1 and event_count("reserved")==1 and d.room_count==0 and d.sources[SRC].sequence==1
		and event_count("activated")==0 and d._markers.is_empty() and s.mission.required.size()==3,
		"two blocked candidates across periods retain a single waiting request")
	for w in extra:
		s.combat.walls.erase(w)
	step(72)
	check(event_count("warning")==1 and event_count("copy_committed")==1 and d.room_count==1,
		"clearance starts a fresh warning and activates exactly one child")


func caps_and_success() -> void:
	if not begin("full source and room budgets"):
		return
	hit(CORE,0.005,5)
	hit(GUN,0.006)
	step(345)
	var d = s.deployment
	check(d.room_budget==2 and d.room_count==2 and d.sources[SRC].created==2
		and d.sources[SRC].children.size()==2 and s.mission.required.size()==5, "two actual children consume both budgets")
	for id: String in [COPY1,COPY2]:
		check(d.actors[id].kind=="N04" and s.combat.targets[id].hp==1 and not d.sources.has(id)
			and s.combat.targets[id].protector=="", "single generation unprotected one HP chase "+id)
	hit(COPY1,s.logic_seconds+0.005)
	step(134)
	check(d.room_count==2 and d.sources[SRC].created==2 and d.pending.is_empty() and event_count("reserved")==2,
		"live source does not refill cumulative budget when a child dies before next period")
	var active_at: Vector3 = s.combat.targets[COPY2].point
	s.room.get_node("Cleaner").position = Vector3(7,0,-6)
	hit(SRC,s.logic_seconds+0.002,5)
	step(12)
	check(s.mission.status=="active" and s.combat.targets[SRC].hp==0 and s.combat.targets[COPY1].hp==0
		and s.combat.targets[COPY2].hp==1 and s.combat.targets[COPY2].point.distance_to(active_at)>0.3,
		"necessary child keeps chasing and holds gate after all initial enemies die")
	var earlier_hp: int = s.combat.hp
	hit(COPY2,s.logic_seconds+0.001)
	step(12)
	check(s.mission.status=="success" and s.combat.hp==earlier_hp and earlier_hp>0 and s.combat.shots.is_empty()
		and d.pending.is_empty() and is_inf(d.next_due()) and event_count("mission_terminal")==1,
		"last required identity opens mission once, no healing or threats")


func activation_edges() -> void:
	for offset: float in [-0.001,0.0,0.001]:
		if not begin("source death vs birth %.3f" % offset):
			return
		step(160)
		hit(SRC,2.7+offset,5)
		hit(CORE,2.7015,5)
		hit(GUN,2.702)
		step(4)
		var born := offset>0.0
		check(s.deployment.room_count==int(born) and s.mission.required.has(COPY1)==born
			and s.deployment.pending.is_empty() and event_count("cancelled")==int(not born)
			and (s.mission.status=="active")==born, "source death before or within birth group cancels uncommitted identity")
		if born:
			hit(COPY1,s.logic_seconds+0.001)
			step(3)
		check(s.mission.status=="success" and s.mission.required.size()==3+int(born)
			and s.deployment.room_count==int(born), "zero or one actual birth can complete room")


func repair_bay() -> void:
	if not begin("H-03 early pulse then real eligibility and geometric boundary"):
		return
	check(s.grid.function_state("H-03")=="infected","starts infected")
	var player = s.room.get_node("Cleaner")
	player.position = Vector3(-3,0,-7.8)
	player.set_replay_enabled(true)
	player.set_replay_input(Vector2.ZERO,Vector2.ZERO,true,false,false,true)
	step(1)
	player.set_replay_input(Vector2.ZERO,Vector2.ZERO,true,false,false,false)
	step(1)
	check(s.resources.energy<100 and s.grid.function_state("H-03")=="conditional" and s.mission.status=="active",
		"paid R4 pulse precleans through gate and cannot claim during battle")
	hit(SRC,s.logic_seconds+0.005,5)
	hit(CORE,s.logic_seconds+0.006,5)
	hit(GUN,s.logic_seconds+0.007)
	step(2)
	check(s.mission.status=="success" and s.grid.function_state("H-03")=="ready", "actual R4 completion unlocks H-03")
	var world := s.grid.snapshot()
	var spec := Space.new()
	spec.card = &"LINK-04"
	for values in [[1.101,4],[1.1,4],[1.1,5]]:
		var grid := Session.InfectionWorld.new()
		grid.restore(world)
		var start := Vector3(-3.0+float(values[0]),0,0)
		check(s.replace_room(spec,424,grid,values[1],5,80,start),"directed LINK-04 start "+str(values))
		s.set_physics_process(false)
		s._physics_process(DT)
		s._physics_process(DT)
		var claim: bool = values[0]<=1.1 and values[1]<5
		record({"type":"bay_sample","distance_input":values[0],"starting_hp":values[1],
			"actual_position":s.room.get_node("Cleaner").position,"actual_hp":s.combat.hp,"state":grid.function_state("H-03")})
		check(s.combat.hp==values[1]+int(claim) and grid.function_state("H-03")==("spent" if claim else "ready"),
			"claim at inclusive radius only when wounded "+str(values))


func child_hp_compatibility() -> void:
	fresh("legacy copy recipe and invalid child HP")
	var roster := Cards.roster("R4")
	var sources := Cards.sources("R4")
	for value in [0,-1,1.5,"1",true]:
		sources[SRC].child_hp = value
		check(not s.deploy_enemies(roster,Cards.protections("R4"),sources,2)
			and s.mission.required.is_empty() and s.combat.targets.is_empty(),
			"invalid child HP rejected before installing actors "+type_string(typeof(value))+" "+str(value))
	sources[SRC].erase("child_hp")
	if not install(roster,Cards.protections("R4"),sources,2):
		return
	step(164)
	check(s.deployment.room_count==1 and s.combat.targets[COPY1].hp==10,
		"omitted override retains historical N04 default in actual copy")


func protector_edges() -> void:
	for offset: float in [-0.00001,0.0,0.00001]:
		for reverse_rows: bool in [false,true]:
			for reverse_ids: bool in [false,true]:
				if not begin("DEC-055 offset %s reverse roster %s reverse shots %s"%[offset,reverse_rows,reverse_ids], reverse_rows):
					return
				s.combat.request_pulse(0.002,s.combat.targets[CORE].point)
				hit(GUN,0.004)
				hit(SRC,0.006)
				hit(CORE,0.008)
				step(64)
				check(s.combat.targets[CORE].hp==4 and s.combat.targets[SRC].hp==4 and s.combat.targets[GUN].hp==1
					and events.any(func(e): return e.type=="target_hit" and e.get("target","")==GUN and e.protected and e.amount==0)
					and events.any(func(e): return e.type=="shot" and e.get("kind","")=="y"),
					"pulse leaves protection live, both cores take white damage, protected N01 gives feedback and fires")
				var t: float = s.logic_seconds+0.005
				if reverse_ids:
					hit(GUN,t+offset)
				hit(CORE,t,4)
				if not reverse_ids:
					hit(GUN,t+offset)
				step(3)
				check(s.combat.targets[CORE].hp==0 and s.combat.targets[GUN].hp==int(offset<0) and event_count("unprotect")==1,
					"true contact order controls independent white damage at core death")
				if offset<0:
					hit(GUN,s.logic_seconds+0.001)
					step(3)
				check(s.combat.targets[GUN].hp==0 and events.filter(func(e): return e.type=="target_death" and e.target==GUN).size()==1,
					"exactly one effective unprotected hit kills shooter")
	if not begin("lethal contact at final target group"):
		return
	hit(SRC,0.005,5)
	hit(CORE,0.005,5)
	hit(GUN,0.005)
	s.combat.spawn_shot("n",s.room.get_node("Cleaner").position,Vector3.RIGHT,0.005,0,5)
	step(2)
	check(s.combat.hp==0 and s.mission.status=="failure" and s.mission.reason=="player_dead" and not s.mission.gate_open(),
		"real same-instant player death locks failure")


func run() -> void:
	var dest := OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(dest.path_join("events.jsonl"),FileAccess.WRITE)
	blocked_points()
	caps_and_success()
	activation_edges()
	repair_bay()
	protector_edges()
	child_hp_compatibility()
	s.stop()
	s.free()
	trace.close()
	var f := FileAccess.open(dest.path_join("results.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"engine":Engine.get_version_info().string,"checks":checks,"failed":failures},"  ",true,true))
	f.close()
	print("P4D R4 checks=",checks.size()," failures=",failures)
	quit(int(failures>0))
