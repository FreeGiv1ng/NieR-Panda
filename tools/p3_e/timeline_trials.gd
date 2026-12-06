extends SceneTree

const World := preload("res://scripts/combat/combat_world.gd")
const Grid := preload("res://scripts/world/infection_world.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
const Energy := preload("res://scripts/combat/shared_energy.gd")
const DT := 1.0 / 60
var c: World
var rows: Array = []
var assertions: Array = []
var case_name := ""
var errors := 0


func _initialize() -> void:
	run.call_deferred()


func start(card: String, title: String) -> void:
	if is_instance_valid(c):
		c.free()
	case_name = title
	c = World.new()
	root.add_child(c)
	c.resources = Energy.new(1, 1)
	c.mission = Mission.new(card, Grid.new())
	c.resolved.connect(func(e):
		var row: Dictionary = e.duplicate(true)
		row["case"] = case_name
		rows.append(row))


func check(description: String, passed: bool) -> void:
	assertions.append([case_name,description,passed])
	if not passed:
		errors += 1


func step(a: Vector3, b: Vector3, at := 0.0, dt := DT) -> void:
	c.step(at, dt, [{"from":a,"to":b,"t0":0.0,"t1":1.0}])
	c.resources.advance_to(c.settled_until(at + dt))


func run() -> void:
	var ground := Vector3(-4,0,0)
	for p: Vector3 in [ground + Vector3(3.5,0,0.5), ground + Vector3(3.5001,0,0.5)]:
		start("R2","outer corner " + str(p))
		step(p,p)
		check("inclusive corner, exclusive exterior",c.hp == (4 if p.x == -0.5 else 5))
	start("R2","continuous 720 U/s")
	step(Vector3(-10,0,0),Vector3(2,0,0))
	check("earliest crossed infected cell", c.hp == 4 and absf(c.protected_until - (1.0+2.5/720.0)) < 1e-7)
	start("R2","dash independent and persistent exposure")
	c.dash_from = 0.0
	c.dash_until = 0.18
	step(ground,ground,0.0,1.25)
	check("damage resumes at 0.18 and 1.18",c.hp == 3 and absf(c.protected_until - 2.18) < 1e-7)
	start("R2","same-time paid pulse while standing")
	check("paid pulse",c.resources.request("pulse",0))
	c.request_pulse(0,ground)
	step(ground,ground)
	check("cleared terrain cannot hurt at instant",c.hp == 5 and c.mission.grid.floor_at("R2",ground) == 0)
	for reverse in [false,true]:
		start("R2","three damage sources " + str(reverse))
		if reverse: c.spawn_shot("n",ground,Vector3.RIGHT,0,0,2)
		c.add_target("fixture",ground,0.35,3,3)
		if not reverse: c.spawn_shot("n",ground,Vector3.RIGHT,0,0,2)
		step(ground,ground)
		var damage := rows.filter(func(e): return e["case"] == case_name and e.type == "damage")
		check("one maximal hit contains all three sources",damage.size()==1 and damage[0].sources.size()==3 and damage[0].amount==3 and c.hp==2)
	var guard := Vector3(0,0,4)
	for node_first in [false,true]:
		for immune in [false,true]:
			start("R5","overlap node first %s immune %s" % [node_first,immune])
			c.mission.node_first = node_first
			if immune: c.protected_until = 1.0
			c.spawn_shot("n",guard,Vector3.RIGHT,0.0,0.0,2,4.8,true,true,"player")
			step(guard,guard)
			check("one orb one impact",c.shots.is_empty() and c.hp == (5 if immune or node_first else 3) and c.mission.integrity == (5 if node_first or immune else 6))
	start("R5","separate target and eligibility")
	c.spawn_shot("y",guard,Vector3.RIGHT,0,0,1,4.8,true,false,"node")
	c.spawn_paid_player(guard,Vector3.RIGHT,0,func(): return c.resources.request("shot",0))
	c.spawn_shot("n",guard,Vector3.RIGHT,0,0,1,4.8,true,true,"player")
	var far := Vector3(5,0,-4)
	step(far,far)
	check("independent tags and player orb harmless",c.mission.integrity == 5)
	start("R5","lethal independent hits at identical instant")
	c.mission.integrity = 1
	c.hp = 1
	c.spawn_shot("n",guard,Vector3.RIGHT,0,0,1,4.8,true,true,"node")
	c.spawn_shot("n",far,Vector3.RIGHT,0,0)
	step(far,far)
	check("both independent deaths recorded; single terminal",c.hp==0 and c.mission.integrity==0 and c.mission.status=="failure")
	for z: float in [1.0,7.0,7.001]:
		start("R5","supply traversal edge " + str(z))
		c.resources.energy = 10
		step(Vector3(-12,0,z),Vector3(12,0,z),0,0.25)
		check("duration 0.125 at +65 on inclusive edge",absf(c.resources.energy-(12.0 + (8.125 if z <= 7.0 else 0.0))) < 1e-7 and not c.mission.supply_active)
	start("R5","supply and deadline temporal frontier")
	c.mission.deadline = 0.1
	c.resources.energy = 0
	step(guard,guard,0,0.25)
	check("supply revokes at cutoff",absf(c.resources.energy-8.5)<1e-7 and not c.mission.supply_active and c.mission.gate_open())
	start("R3","in-memory active room clock and real roster")
	c.add_target("real",far,0.4,1)
	c.mission.enroll("real",c.targets)
	c.mission.seal_roster()
	c.mission.d04 = "B"
	var stored := c.mission.export_state(3.0)
	var resumed := Mission.new("R3",c.mission.grid,20.0)
	check("unmaterialized required identity rejected atomically",not resumed.restore_state(stored,20.0,{}) and resumed.next_spread == 28.0)
	check("rebased spread time and same real identifiers",resumed.restore_state(stored,20.0,c.targets) and resumed.next_spread==25.0 and resumed.required.has("real") and resumed.d04=="B")
	start("R5","in-memory guard clock and independent integrity")
	c.spawn_shot("n",guard,Vector3.RIGHT,0,0,1,4.8,true,true)
	step(far,far)
	stored = c.mission.export_state(2.0)
	resumed = Mission.new("R5",c.mission.grid,8.0)
	check("remaining time, integrity, and fresh supply geometry",resumed.restore_state(stored,8.0,{}) and resumed.deadline==36.0 and resumed.integrity==5 and not resumed.supply_active)
	print(JSON.stringify({"errors":errors,"assertions":assertions,"events":rows},"",true,true))
	c.free()
	quit(0 if errors == 0 else 1)
