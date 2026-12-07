extends "res://tools/p4_d/route.gd"

const WEST := "R4.WestGun"
const EAST := "R4.EastGun"
const CHASE_W := "R4.WestChaser"
const CHASE_E := "R4.EastChaser"
const EXTRA := [WEST,EAST,CHASE_W,CHASE_E]

func verify_r4_entry() -> bool:
	var ids := [SOURCE,CORE,GUN,WEST,EAST,CHASE_W,CHASE_E]
	if not check("七名必要敌人部署并封闭名单",flow.phase=="battle" and not s.suspended
			and live_count()==7 and s.mission.required.size()==7 and s.mission.required.has_all(ids)
			and s.mission.roster_sealed and s.deployment.room_count==0,where()): return false
	for id: String in ids:
		var target: Dictionary = s.combat.targets[id]
		check("初始血量与唯一保护归属 "+id,target.hp==(5 if id in [SOURCE,CORE] else 1)
			and target.protector==(CORE if id==GUN else ""),[target.point,target.hp,target.protector])
	return true

func fight_r4() -> bool:
	scenario = "七敌 R4 " + route_name
	var expected := int({"suppress":0,"shield":1,"budget":2}[route_name])
	if route_name=="budget":
		for i in 75:
			if hits.get(GUN+"/0",0)>0: break
			await tick(Vector2.ZERO,s.combat.targets[GUN].point,true)
		check("受护射手挡住真实白弹",s.combat.targets[GUN].hp==1 and hits.get(GUN+"/0",0)>0,where())
	var early := [SOURCE,CHASE_W,EAST,CHASE_E,WEST,CORE,GUN]
	if route_name=="shield":
		early = [CORE,GUN,CHASE_W,EAST,CHASE_E,SOURCE]
	elif route_name=="budget":
		early = [CORE,GUN,CHASE_W,EAST,CHASE_E]
	for id: String in early:
		if not await shoot_actor(id): return false
	if route_name=="budget":
		for i in 420:
			if s.deployment.room_count>=2 or flow.failure_reason()!="": break
			await tick()
		check("两子代必要名单及源累计预算",s.deployment.sources[SOURCE].children.size()==2
			and s.mission.required.size()==9,s.deployment.snapshot())
		if not await walk(Vector2(0,-4)) or not await shoot_actor(WEST) or not await shoot_actor(SOURCE): return false
	var children: Array = s.deployment.sources[SOURCE].children.keys()
	if not check("按战术实际生成子代，源死后无预约",s.deployment.room_count==expected and
			s.deployment.pending.is_empty() and s.combat.targets[SOURCE].hp==0,s.deployment.snapshot()): return false
	if expected>0:
		check("存活必要子代仍闭锁门",children.size()>0 and s.mission.status=="active" and flow.closed_gates.R4,children)
		for id: String in children:
			if not await shoot_actor(id): return false
	if route_name=="shield" and not await shoot_actor(WEST): return false
	await idle(2)
	if not check("七名初始及全部实际子代死亡才开门",s.mission.status=="success" and s.combat.hp>0
			and live_count()==0 and s.combat.shots.is_empty() and not flow.closed_gates.R4
			and s.mission.required.size()==7+expected,[where(),s.mission.required]): return false
	var terminal: float = s.mission.terminal_at
	await idle(195)
	return check("终态后无后续生成",s.mission.terminal_at==terminal and live_count()==0
		and s.deployment.room_count==expected,where())
