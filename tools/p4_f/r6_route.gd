extends RefCounted

# Controls shared by the campaign route and a short repeatable combat trial.
const SHIELD := "R6.S-V02"
const SOURCE := "R6.S-V01"
const ROTOR := "R6.N03-R"
const ARROWS := ["R6.WestChaser","R6.EastChaser","R6.WestGun","R6.EastGun"]

static func fight(driver, copies: int, purify := false) -> bool:
	var s = driver.s
	var start: float = s.logic_seconds
	var initial: int = s.mission.required.size()
	var initial_hp: int = s.combat.hp
	driver.note("r6_entry",{"start":start,"hp":initial_hp,"cap":s.combat.max_hp,
		"budget":s.deployment.snapshot(),"required":s.mission.required.duplicate()})
	if not driver.check("R6 实际保护关系",s.combat.targets[SOURCE].protector==SHIELD and
			s.combat.targets.keys().all(func(id): return id==SOURCE or s.combat.targets[id].protector==""),
			s.mission.required): return false
	var firing_order := [SHIELD,SOURCE,ROTOR] if copies==0 else [ROTOR,SHIELD,SOURCE]
	var issued := {}
	var desired_cleansing := Vector3(-4,0,3)
	for i in 1800:
		if s.mission.status!="active": break
		var here: Vector3 = s.room.get_node("Cleaner").position
		var offset := Vector2.ZERO
		var choice := ""
		var pending_cleansing: bool = purify and s.grid.infected("R6.A")
		if pending_cleansing:
			offset = Vector2(desired_cleansing.x-here.x,desired_cleansing.z-here.z)
		elif i<58 and copies==0:
			offset = Vector2(1,-1)
		# Choose a target per accepted shot, accounting for whites still flying.
		var menu: Array = firing_order.duplicate()
		menu.append_array(ARROWS)
		menu.append_array(s.deployment.sources[SOURCE].children.keys())
		for id: String in menu:
			if not s.combat.targets.has(id) or s.combat.targets[id].hp<=0: continue
			if id==SOURCE and s.deployment.room_count<copies: continue
			var history: Array = issued.get(id,[])
			var remaining: int = s.combat.targets[id].hp
			var still_flying := 0
			for white: int in history:
				if s.combat.shots.has(white): still_flying += 1
			if still_flying>=remaining: continue
			choice = id
			break
		var aim: Vector3 = s.combat.targets[choice].point if choice!="" else Vector3.ZERO
		var before_id: int = s.combat._next_id
		await driver.tick(offset,aim,choice!="",false,
				pending_cleansing and here.distance_to(desired_cleansing)<4.0)
		if choice!="":
			for id: int in s.combat.shots.keys():
				if id>=before_id and s.combat.shots[id].kind=="player":
					issued.get_or_add(choice,[]).append(id)
	var actual := {"duration":s.mission.terminal_at-start,"start_hp":initial_hp,"hp":s.combat.hp,
		"energy":s.resources.energy,"copies":s.deployment.room_count,"required":s.mission.required.duplicate(),
		"infected":s.grid.infected("R6.A"),"remaining_tiles":s.grid.remaining("R6.A").size(),
		"status":s.mission.status}
	driver.note("r6_result",actual)
	return driver.check("R6 实际子代与全部必要目标清场",s.mission.status=="success" and
		s.combat.hp>0 and s.deployment.room_count==copies and s.mission.required.size()==initial+copies and
		s.combat.shots.is_empty() and s.deployment.pending.is_empty() and s.grid.infected("R6.A")!=purify,actual)
