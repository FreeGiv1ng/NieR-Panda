extends SceneTree

const World := preload("res://scripts/combat/combat_world.gd")
const Fixture := preload("res://tools/p3_c/fixture_shots.gd")
const T := preload("res://scripts/combat/tuning.gd")
const STEP := 1.0/60.0
const H := 0.58
var world: World
var folder := ""
var trace: FileAccess
var scenario := ""
var tick := 0
var total := 0
var events: Array[Dictionary] = []
var checks: Array[Dictionary] = []
var failures: Array[String] = []
var birth_by_id := {}
var lifetimes_valid := true


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(folder+"/trace.jsonl",FileAccess.WRITE)
	await physics_frame
	var first := Engine.get_process_frames()
	await attributes()
	await contests()
	await hazard_order()
	await immunity()
	await path_tests()
	await tick_boundaries()
	await protection()
	await thin_walls()
	check(lifetimes_valid,"every exit in every scenario is at or after recorded birth")
	world.free()
	trace.close()
	var report := {"engine":Engine.get_version_info().string,"physics_steps":total,"physics_dt":STEP,
			"display_frames":Engine.get_process_frames()-first,"group_seconds":T.TIME_EPS,
			"assertions":checks,"failures":failures}
	var file := FileAccess.open(folder+"/results.json",FileAccess.WRITE)
	file.store_line(JSON.stringify(report,"  ",true,true))
	file.close()
	print("P3-C combat: steps=",total," assertions=",checks.size()," failed=",failures)
	quit(0 if failures.is_empty() else 1)


func reset(label: String) -> void:
	if world:
		world.free()
	scenario = label
	tick = 0
	events.clear()
	birth_by_id.clear()
	world = World.new()
	root.add_child(world)
	world.resolved.connect(_event)


func _event(e: Dictionary) -> void:
	if e.type=="shot":
		birth_by_id[e.id]=e.time
	elif e.type=="exit":
		lifetimes_valid = lifetimes_valid and birth_by_id.has(e.id) and e.time>=birth_by_id[e.id]
	events.append(e)
	_trace({"event":_json_value(e)})


func _json_value(value: Variant) -> Variant:
	if value is Dictionary:
		var entries := {}
		for key in value:
			entries[key] = _json_value(value[key])
		return entries
	if value is Vector2:
		return [value.x,value.y]
	if value is Vector3:
		return xyz(value)
	if value is Transform3D:
		return {"origin":xyz(value.origin),"basis":[xyz(value.basis.x),xyz(value.basis.y),xyz(value.basis.z)]}
	return value


func _trace(data: Dictionary) -> void:
	data.scenario = scenario
	data.tick = tick
	trace.store_line(JSON.stringify(data,"",true,true))


func xyz(v: Vector3) -> Array:
	return [v.x,v.y,v.z]


func p(x: float,z: float = 0) -> Vector3:
	return Vector3(x,H,z)


func frame(path: Array = []) -> void:
	await physics_frame
	world.step(tick*STEP,STEP,path)
	var active := []
	for shot: Dictionary in world.shots.values():
		active.append({"id":shot.id,"kind":shot.kind,"pos":xyz(shot.pos)})
	var health := {}
	for key: String in world.targets:
		health[key] = world.targets[key].hp
	_trace({"step_end":(tick+1)*STEP,"hp":world.hp,"failed":world.failed,"shots":active,"target_hp":health})
	tick += 1
	total += 1


func check(ok: bool, name: String) -> void:
	checks.append({"case":scenario,"assertion":name,"passed":ok})
	if not ok:
		failures.append(scenario+" / "+name)


func of(kind: String) -> Array:
	return events.filter(func(e): return e.type == kind)


func path(a: Vector3,b: Vector3) -> Array:
	return [{"from":a,"to":b,"t0":0.0,"t1":1.0}]


func white(x: float,z: float = 0.0,speed: float = 16.0) -> int:
	return Fixture.player(world,p(x,z),Vector3.RIGHT,tick*STEP,speed)


func orb(kind: String,x: float,z: float = 0.0,speed: float = 5.0,damage: int = 1) -> int:
	return world.spawn_shot(kind,p(x,z),Vector3.LEFT,tick*STEP,speed,damage)


func attributes() -> void:
	reset("paid shots and flight")
	check(world.spawn_shot("player",p(0),Vector3.RIGHT,0) == 0,"public enemy emitter rejects player")
	check(world.spawn_paid_player(p(0),Vector3.RIGHT,0,func(): return false) == 0,"unpaid denied")
	check(orb("n",0,0,NAN)==0 and world.spawn_shot("n",p(0),Vector3.RIGHT,0,16,1,INF)==0,"reject nonfinite speed and life")
	var a := world.spawn_paid_player(p(0),Vector3.RIGHT,0,func(): return true)
	var b := orb("y",3,1.0)
	var c := orb("n",3,1.0)
	check(world.shots[a].expires == 1.6 and world.shots[b].expires == 4.8,"configured lifetimes")
	check(world.shots[b].interceptable and not world.shots[c].interceptable,"separate cancel attribute")
	check(world.shots[b].faction == world.shots[c].faction and world.shots[a].faction != world.shots[b].faction,"factions")
	await frame()
	check(absf(world.shots[a].pos.x-16*STEP)<1e-6,"16 u/s")
	check(absf(world.shots[b].pos.x-(3-5*STEP))<1e-6,"5 u/s")
	check(world.shots.size()==3,"coincident same-faction orbs survive")
	for i in 288:
		await frame()
	check(world.shots.is_empty() and world.get_child_count()==0,"all visual entities released")
	check(of("exit").size()==3 and of("cancel").is_empty(),"no friendly interception")
	reset("N crosses the full player trajectory")
	white(0)
	orb("n",0.95)
	for i in 8:
		await frame()
	check(world.shots.size()==2 and of("cancel").is_empty(),"N overlaps and exits other side")
	reset("DEC-109 expanded interception")
	white(0)
	orb("y",0.6,0.54)
	for i in 5:
		await frame()
	check(of("cancel").size()==1,"offset .54 within .11+.4425 while outside old radius")
	reset("outside interception envelope")
	white(0)
	orb("y",0.6,0.56)
	for i in 5:
		await frame()
	check(of("cancel").is_empty(),"offset .56 exceeds new width")


func contests() -> void:
	for reverse: bool in [false,true]:
		reset("two versus three order "+str(reverse))
		var whites := []
		var yellows := []
		if reverse:
			for i in 3: yellows.append(orb("y",0.91))
		for i in 2: whites.append(white(0))
		if not reverse:
			for i in 3: yellows.append(orb("y",0.91))
		# Reverse actual dictionary traversal, separately from spawn ID order.
		var reversed := {}
		var ids := world.shots.keys()
		ids.reverse()
		for id in ids: reversed[id] = world.shots[id]
		world.shots = reversed
		await frame()
		var matches := of("cancel")
		check(matches.size()==2 and world.shots.size()==1,"two one-to-one pairs")
		if matches.size()==2:
			check(matches[0].id==whites[0] and matches[1].id==whites[1],"stable white identities")
			check(matches[0].other==yellows[0] and matches[1].other==yellows[1],"stable Y identities")
		await frame()
		check(world.shots.has(yellows[2]) and absf(world.shots[yellows[2]].pos.x-(0.91-10*STEP))<1e-6,"unmatched trajectory continues")


func hazard_order() -> void:
	var still := path(Vector3.ZERO,Vector3.ZERO)
	for shift: float in [-0.002,0.0,0.002]:
		reset("interception versus hurt "+str(shift))
		var hurt_t := (0.8-0.4425-0.30)/5
		var initial_white := 0.8-0.26-0.4425-21*hurt_t
		white(initial_white+shift)
		orb("y",0.8)
		await frame(still)
		if shift < 0:
			check(world.hp==4 and of("cancel").is_empty(),"earlier hurt survives later attempted cancel")
			if not of("damage").is_empty(): check(absf(of("damage")[0].time-hurt_t)<1e-7,"analytic contact time")
		else:
			check(world.hp==5 and of("cancel").size()==1,"equal or earlier cancel prevents corresponding hurt")
	for reverse: bool in [false,true]:
		reset("same-time unequal integer damage order "+str(reverse))
		for d: int in ([3,1] if reverse else [1,3]):
			orb("n",0.8,0,5,d)
		await frame(still)
		check(world.hp==2 and of("damage").size()==1,"highest damage applied once")
		check(world.shots.is_empty(),"only effective simultaneous hitters consumed")
	reset("distinct times in a single step")
	orb("n",0.80,0,5,1)
	var later := orb("n",0.801,0,5,3)
	await frame(still)
	check(world.hp==4 and world.shots.has(later),"earliest valid damage, later protected orb survives")
	check(of("immune").size()==1,"immune touch recorded")
	reset("death")
	var denied_on_publication := []
	world.resolved.connect(func(e):
		if e.type=="damage": denied_on_publication.append(orb("n",30)))
	orb("n",0.80,0,5,5)
	orb("y",4)
	await frame(still)
	check(world.failed and world.hp==0 and of("death").size()==1 and world.shots.is_empty(),"failure cancels outstanding entities")
	check(denied_on_publication==[0],"defeat already locked during damage callback")
	check(orb("n",0)==0 and world.spawn_paid_player(p(2),Vector3.RIGHT,STEP,func(): return true)==0,"dead cannot act")
	await frame(still)
	check(of("damage").size()==1 and absf(world.failed_at-0.0115)<1e-6,"death at actual contact")


func immunity() -> void:
	reset("standing hazard + independently ending protection")
	var still := path(Vector3.ZERO,Vector3.ZERO)
	world.add_target("contact",Vector3.ZERO,0.5,4,1)
	world.immunity_intervals.assign([Vector2(0.80,1.125),Vector2(1.10,1.208)])
	for i in 135:
		await frame(still)
	var damage := of("damage")
	check(damage.size()==3 and world.hp==2,"persistent overlap hits after independent union")
	if damage.size()==3:
		check(damage[0].time==0 and absf(damage[1].time-1.208)<1e-6 and absf(damage[2].time-2.208)<1e-6,"exact expiry, no refresh and no stacked extension")
	reset("immune projectile")
	world.immunity_intervals.assign([Vector2(0,0.007)])
	orb("n",0.6,0,0,1)
	await frame(still)
	check(of("immune").size()==1 and of("damage").size()==1 and world.shots.is_empty(),"initial immune projectile survives to hurt at expiry")
	if not of("damage").is_empty(): check(absf(of("damage")[0].time-0.007)<1e-7,"inside-step vulnerability transition")
	reset("contact exactly at piecewise seam and guard ends in next segment")
	world.protected_until = 0.012
	orb("n",0,0,0)
	await frame([{"from":p(-1),"to":p(-0.7425),"t0":0.0,"t1":0.5},
			{"from":p(-0.7425),"to":p(-0.60),"t0":0.5,"t1":1.0}])
	var damage_after_seam := of("damage")
	check(world.hp==4 and damage_after_seam.size()==1 and absf(damage_after_seam[0].time-0.012)<1e-7,"merged source retains later overlapping segment")


func path_tests() -> void:
	reset("player changes direction inside tick")
	orb("n",0,0,0)
	var a := Vector3(-1,0,0)
	var b := Vector3(0,0,0)
	var c := Vector3(-1,0,1)
	await frame([{"from":a,"to":b,"t0":0.0,"t1":0.5},{"from":b,"to":c,"t0":0.5,"t1":1.0}])
	check(world.hp==4,"folded path crosses orb while endpoint chord misses")
	if not of("damage").is_empty(): check(absf(of("damage")[0].time-STEP*.5*(1-.7425))<1e-7,"piecewise analytic TOI")
	reset("initial tangency and endpoint")
	var end_x := 0.7425+5*STEP
	orb("n",end_x)
	await frame(path(Vector3.ZERO,Vector3.ZERO))
	await frame([])
	check(world.hp==4 and of("damage").size()==1,"inclusive endpoint retained even with no following player segment")
	reset("swept tangent")
	orb("y",1.0,0.7425,150)
	await frame(path(Vector3.ZERO,Vector3.ZERO))
	check(world.hp==4,"tangent on expanded orb and hurt disc")
	reset("beyond tangent")
	orb("y",1.0,0.7426,150)
	await frame(path(Vector3.ZERO,Vector3.ZERO))
	check(world.hp==5,"positive separation misses")


func tick_boundaries() -> void:
	var still := path(Vector3.ZERO,Vector3.ZERO)
	for action: String in ["cancel","damage"]:
		var single := {}
		for split: bool in [false,true]:
			reset("right end "+action+" split "+str(split))
			var pos_x := 0.7425+5*STEP
			orb("y",pos_x)
			if split:
				await frame(still)
			if action == "cancel":
				world.spawn_paid_player(p(0.50),Vector3.RIGHT,STEP,func(): return true)
			else:
				world.spawn_shot("n",p(0.50),Vector3.LEFT,STEP,5,3)
			if split:
				await frame(still)
			else:
				await physics_frame
				world.step(0,2*STEP,still)
				total+=1
			var outcome := {"hp":world.hp,"damage":of("damage").size(),"cancel":of("cancel").size(),
					"exits":of("exit").size(),"remaining":world.shots.size()}
			check(world.hp == (5 if action=="cancel" else 2),"same-clock birth participates in settlement")
			if split:
				check(outcome==single,"two steps and one interval agree on complete disposition")
			else:
				single = outcome
	reset("before seam separate time")
	orb("y",0.7425+5*(STEP-0.00001))
	await frame(still)
	var shot := world.spawn_paid_player(p(0.50),Vector3.RIGHT,STEP,func(): return true)
	await frame(still)
	check(world.hp==4 and world.shots.has(shot) and of("cancel").is_empty(),"earlier hit cannot be undone at next tick")
	reset("moving target stops at defeat")
	world.add_target("mobile",p(2),0.4,3)
	world.targets.mobile.next_pose.origin = p(4)
	orb("n",0.8,0,5,5)
	await frame(still)
	var expected := lerpf(2,4,0.0115/STEP)
	check(world.failed and absf(world.targets.mobile.pose.origin.x-expected)<1e-5 and world.targets.mobile.pose.origin==world.targets.mobile.point,"target pose and point stop at fatal time")
	for noise: bool in [false,true]:
		reset("protection ends near unrelated expiry "+str(noise))
		world.protected_until = 0.01
		world.spawn_shot("n",p(0.65),Vector3.RIGHT,0,1)
		if noise:
			world.spawn_shot("n",p(10),Vector3.RIGHT,0,1,1,0.01-0.5*T.TIME_EPS)
		await frame(still)
		var damage := of("damage")
		check(world.hp==4 and damage.size()==1 and absf(damage[0].time-0.01)<1e-12,"unrelated expiry cannot suppress or shift vulnerability")
	for gap: float in [0.3,0.8]:
		reset("anchored tolerance spans seam "+str(gap))
		orb("y",0.7425+50*(STEP-gap*T.TIME_EPS),0,50)
		await frame(still)
		world.spawn_paid_player(p(0.50),Vector3.RIGHT,STEP+gap*T.TIME_EPS,func(): return true)
		await frame(still)
		check(world.hp==(5 if gap < 0.5 else 4),"bound whole group by earliest actual TOI")
	reset("protected overlap and new weaker threat at exact expiry")
	world.protected_until = 0.01
	world.spawn_shot("n",p(.65),Vector3.RIGHT,.01-0.5*T.TIME_EPS,1,3)
	world.spawn_shot("n",p(.65),Vector3.RIGHT,.01,1,1)
	await frame(still)
	check(world.hp==2 and of("damage").size()==1 and world.shots.is_empty(),"all contacts effective at protection end enter max-damage comparison")
	reset("close clock on deferred lifetime")
	world.spawn_shot("n",p(10),Vector3.RIGHT,0,1,1,STEP)
	await frame(still)
	world.clear_combat("session_exit",STEP)
	check(of("exit").size()==1 and of("exit")[0].reason=="lifetime" and of("exit")[0].time==STEP,"final endpoint flushed on teardown")
	reset("close clock on endpoint death")
	orb("n",0.7425+5*STEP,0,5,5)
	await frame(still)
	world.clear_combat("session_exit",STEP)
	check(world.failed and of("death").size()==1 and absf(world.failed_at-STEP)<T.TIME_EPS,"terminal hazard committed when no more inputs can arrive")
	reset("rotating rigid part witness")
	var shield := preload("res://assets/models/p2_c/block_shield.tscn").instantiate()
	var parts := preload("res://scripts/combat/parts.gd").read_parts(shield, H)
	shield.free()
	world.add_parts_target("turn",parts,Transform3D.IDENTITY,4,"black")
	world.targets.turn.next_pose = Transform3D(Basis(Vector3.UP,0.04),Vector3(0.05,0,0))
	white(-0.7,0.35)
	await frame()
	var hits := of("target_hit")
	check(hits.size()==1,"rotating target reports a witness")
	if hits.size()==1:
		var e: Dictionary = hits[0]
		var w: Vector2 = e.witness_xz_by_part.black
		var arm: Vector3 = Vector3(w.x,0,w.y)-e.target_pose.origin
		var angular_check := Vector3(0,0.04/STEP,0)
		var expected_relative := Vector3(16.0-0.05/STEP,0,0)-angular_check.cross(arm)
		check(e.target_angular_velocity.distance_to(angular_check)<0.0001 and e.relative_velocity_by_part.black.distance_to(expected_relative)<0.0001 and expected_relative.distance_to(e.root_relative_velocity)>0.1,"independent omega cross arm and translation at surface point")


func protection() -> void:
	for policy: String in ["ordinary","boss"]:
		for reverse: bool in [false,true]:
			for dx: float in [-0.002,0.0,0.002]:
				reset("guard "+policy+" order "+str(reverse)+" offset "+str(dx))
				world.add_target("core",p(1.0,0),0.5,1)
				world.add_target("protected",p(1.0,3),0.5,4)
				world.targets.protected.protector = "core"
				world.targets.protected.protection = policy
				if reverse: white(dx,3)
				white(0)
				if not reverse: white(dx,3)
				await frame()
				var expected := 3 if dx < 0 or (dx == 0 and policy=="ordinary") else 4
				check(world.targets.core.hp==0 and world.targets.protected.hp==expected,"DEC-055 / DEC-064 recipient health")
				check(world.shots.is_empty(),"two independent nonpiercing projectiles")


func thin_walls() -> void:
	for speed: float in [16.0,150.0,1500.0]:
		for angle: float in [0.0,25.0,-40.0]:
			reset("thin wall speed "+str(speed)+" angle "+str(angle))
			var normal := Vector2.RIGHT.rotated(deg_to_rad(angle))
			var tangent := normal.orthogonal()
			var polygon := PackedVector2Array()
			for v: Vector2 in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
				polygon.append(normal*v.x*0.025+tangent*v.y*4.0)
			world.walls = [{"id":"thin_0.05","polygon":polygon}]
			var dir := Vector3(normal.x,0,normal.y)
			Fixture.player(world,-dir*1.0+Vector3.UP*H,dir,0,speed)
			for i in 4:
				await frame()
			var exits := of("exit")
			check(exits.size()==1 and exits[0].reason=="wall","swept wall contact")
			if exits.size()==1:
				check(absf(exits[0].time-(1.0-0.26-0.025)/speed)<1e-7,"analytical thin wall TOI")
				check(absf(exits[0].position.dot(dir)+0.285)<1e-5,"physical center on entry face")
				var contact: Dictionary = of("contact")[0]
				check(absf(contact.witness_xz.dot(normal)+0.025)<0.00001,"reported surface witness on wall face")
