extends SceneTree

const Combat := preload("res://scripts/combat/combat_world.gd")
const Grid := preload("res://scripts/world/infection_world.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
const Config := preload("res://scripts/world/infection_config.gd")
const Energy := preload("res://scripts/combat/shared_energy.gd")
var world: Combat
var results: Array = []
var claims: Array = []
var failures: Array = []
var now := 0.0
var dt := 1.0 / 60.0


func _initialize() -> void:
	run.call_deferred()


func start(room: String, grid: Grid, current: int, maximum := 5) -> void:
	if is_instance_valid(world):
		world.free()
	world = Combat.new()
	root.add_child(world)
	world.mission = Mission.new(room,grid)
	world.resources = Energy.new(1,1)
	world.set_life(current,maximum)
	world.resolved.connect(func(e):
		if e.type in ["function_claimed","damage","death"]:
			claims.append(e.duplicate(true)))
	now = 0


func sweep(a: Vector3,b: Vector3) -> void:
	world.step(now,dt,[{"from":a,"to":b,"t0":0.0,"t1":1.0}])
	now += dt


func check(label: String, condition: bool) -> void:
	results.append({"label":label,"passed":condition,"time":now,"hp":world.hp,"maximum":world.max_hp,
		"room":world.mission.room,"reward":world.mission.reward_id,
		"state":world.mission.grid.function_state(world.mission.reward_id),
		"spent":world.mission.grid.snapshot().spent})
	if not condition:
		failures.append(label)


func run() -> void:
	var center := Vector3(-3,0,0)
	for id: String in Config.UPSTREAM:
		var grid := Grid.new()
		var room: String = Config.FUNCTIONS[id][1]
		start(room,grid,3)
		sweep(center,center)
		check(id+" infected",world.hp==3 and grid.function_state(id)=="infected")
		grid.pulse(Config.UPSTREAM[id],Vector3(-3,0,-7.5))
		sweep(center,center)
		check(id+" cross-wall unlock only",world.hp==3 and grid.function_state(id)=="conditional")
		grid.set_terminal(Config.UPSTREAM[id],"success")
		world.hp = 5
		sweep(center,center)
		check(id+" full retains reward",grid.function_state(id)=="ready" and world.hp==5)
		world.hp = 3
		var exterior := center+Vector3(0,0,1.1001)
		sweep(exterior,exterior)
		check(id+" beyond closed radius",grid.function_state(id)=="ready" and world.hp==3)
		# Both ends outside the pickup disk. This segment just touches its boundary.
		var a := center+Vector3(-4,0,1.1)
		var b := center+Vector3(4,0,1.1)
		sweep(a,b)
		check(id+" swept tangent at 480 units/s",world.hp==4 and grid.function_state(id)=="spent")
		grid.pulse(room,center)
		var restored := Grid.new()
		var restored_ok := restored.restore(grid.snapshot())
		start(room,restored,4)
		sweep(center,center)
		check(id+" reloaded spent identity",restored_ok and world.hp==4 and restored.function_state(id)=="spent")
	for initial in [3,5]:
		var grid := Grid.new()
		start("REST",grid,initial)
		var crystal := Vector3(3,0,0)
		sweep(crystal,crystal)
		check("F initially locked "+str(initial),world.max_hp==5 and world.hp==initial)
		grid.pulse("REST",Vector3(-2,0,0))
		var file_pos := Vector3(-2,0,0)
		sweep(file_pos,file_pos)
		check("F clean before taking "+str(initial),grid.function_state("Capacity")=="ready" and world.max_hp==5)
		grid.mark_checkpoint("CP-02","skipped")
		sweep(crystal,crystal)
		check("F claimed after skip "+str(initial),world.hp==initial+1 and world.max_hp==6 and grid.function_state("Capacity")=="spent")
		grid.pulse("REST",crystal)
		sweep(crystal,crystal)
		check("F cannot stack "+str(initial),world.hp==initial+1 and world.max_hp==6)
		check("invalid life rejected "+str(initial),not world.set_life(7,6) and not world.set_life(1,7) and not world.set_life(0,5) and world.hp==initial+1)
	var grid := Grid.new()
	grid.pulse("LINK-02",center)
	grid.set_terminal("R1","success")
	start("LINK-02",grid,1)
	world.spawn_shot("n",center,Vector3.RIGHT,0.0,0.0)
	sweep(center,center)
	check("truly simultaneous lethal hit leaves H unused",world.failed and world.hp==0 and grid.function_state("H-01")=="ready")
	world.free()
	print("P3F_REWARDS ",JSON.stringify({"assertions":results,"events":claims,"failures":failures},"",true,true))
	quit(int(not failures.is_empty()))
