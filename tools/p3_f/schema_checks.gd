extends SceneTree

const Schema := preload("res://scripts/recovery/checkpoint_schema.gd")
const World := preload("res://scripts/world/infection_world.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
var checks := 0
var failed := 0


func check(label: String, value: bool) -> void:
	checks += 1
	if not value:
		failed += 1
	print(JSON.stringify({"assertion":label,"pass":value}))


func _initialize() -> void:
	var grid := World.new()
	grid.mark_story_complete()
	grid.mark_checkpoint("CP-01","active")
	var snap := {"config":Schema.CONFIG,"version":1,"checkpoint":"CP-01","kind":"checkpoint",
		"hp":5,"max_hp":5,"energy":100.0,"room":"STORY","spawn":Vector3(0,0,1.5),"seed":1,
		"world":grid.snapshot(),"missions":{},"completed":false}
	check("valid first checkpoint",Schema.validate(snap))
	var mutations := {
		"config":[{},17], "version":[1.0,2], "checkpoint":["CP-04",{}], "hp":[-1,0,1.5,6],
		"max_hp":[4,7,6],"energy":[0.1,NAN,INF],"room":["ACCESS",false],
		"spawn":[Vector3.INF,Vector3.ZERO],"missions":[[]],"completed":[true,0],"seed":[3.4]
	}
	for field: String in mutations:
		for value in mutations[field]:
			var bad := snap.duplicate(true)
			bad[field] = value
			check("reject %s=%s" % [field,str(value)],not Schema.validate(bad))
	for id in ["H-01","Capacity"]:
		var bad := snap.duplicate(true)
		bad.world.spent[id] = true
		check("reject illegal reward "+id,not Schema.validate(bad))
	for id in ["CP-02","CP-BOSS"]:
		var bad := snap.duplicate(true)
		bad.world.checkpoints[id] = "active"
		check("reject future gate "+id,not Schema.validate(bad))
	var unknown := snap.duplicate(true)
	unknown.world.zones["R2.A"].node_path = "transient"
	check("reject unrecognized zone field",not Schema.validate(unknown))
	grid.set_terminal("R6","success")
	var forged := snap.duplicate(true)
	forged.world = grid.snapshot()
	var mission := Mission.new("R6",grid)
	mission.reason = "goals_completed"
	mission.seal_roster()
	forged.missions.R6 = mission.export_state(0)
	check("reject future R6 even with matching mission",not Schema.validate(forged))
	_check_success_goals(snap)
	print("SCHEMA checks=",checks," failures=",failed)
	quit(int(failed != 0))


func _check_success_goals(first: Dictionary) -> void:
	var grid := World.new()
	grid.restore(first.world)
	var s := first.duplicate(true)
	s.checkpoint = "CP-02"
	s.room = "REST"
	s.spawn = Schema.POINTS["CP-02"][2]
	grid.mark_checkpoint("CP-02","active")
	for card in ["R1","R2","R3"]:
		grid.set_terminal(card,"success")
		var task := Mission.new(card,grid)
		task.reason = "goals_completed"
		task.seal_roster()
		s.missions[card] = task.export_state(0)
	grid.pulse("R3",Vector3(0,0,-5),0) # S -> A/B/C (60%)
	grid.pulse("R3",Vector3(6,0,3),0) # D reaches 80%
	s.world = grid.snapshot()
	check("reject successful R1 with infected files",not Schema.validate(s))
	grid.pulse("R1",Vector3(-4,0,1),0)
	s.world = grid.snapshot()
	check("reject only A clean in successful R1",not Schema.validate(s))
	grid.pulse("R1",Vector3(5,0,-3),0)
	s.world = grid.snapshot()
	check("accept successful R1 all files and R3 exactly 80%",Schema.validate(s))
	var under := s.duplicate(true)
	under.world.zones["R3.D"] = first.world.zones["R3.D"]
	check("reject successful R3 with only 60%",not Schema.validate(under))
	grid.pulse("R3",Vector3(-6,0,3),0)
	s.world = grid.snapshot()
	check("accept further cleansing of successful R3 to 100%",Schema.validate(s))
	grid.mark_checkpoint("CP-03","active")
	s.checkpoint = "CP-03"
	s.room = "LINK-05"
	s.spawn = Schema.POINTS["CP-03"][2]
	for card in ["R4","R5"]:
		grid.set_terminal(card,"success")
		var task := Mission.new(card,grid)
		task.reason = "guard_completed" if card == "R5" else "goals_completed"
		task.seal_roster()
		if card == "R5":
			task.terminal_at = Mission.GUARD_DURATION
			task.deadline = Mission.GUARD_DURATION
			task.integrity = 1
		s.missions[card] = task.export_state(30)
	s.world = grid.snapshot()
	check("accept surviving 1-integrity guardian",Schema.validate(s))
	s.missions.R5.integrity = 0
	check("reject successful guardian with zero integrity",not Schema.validate(s))
