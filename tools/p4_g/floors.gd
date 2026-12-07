extends "res://tools/p4_g/route.gd"

# Start from a real five-capacity CP-BOSS. Only use movement, fire and pulse.
var damage_sources := []
var map_samples := []
var actual_payments := []
var preserve_east := false
var board_persisted := true
var local_pulses := []
var last_map := []
var touches := {}
var orbit_index := 0
var had_inertia := false
var phase_after_clean := []
var inherited_chasers := []
var nearest_rear := INF
var minimum_energy := INF
var contact_at_rear := 0
const WAYPOINTS := [Vector2(12,10),Vector2(12,-10.5),Vector2(-12,-10.5),Vector2(-12,10)]

func combat_event(e: Dictionary) -> void:
	super.combat_event(e)
	if s.card==&"B" and e.type=="damage": damage_sources.append(e.duplicate(true))
	if s.card==&"B" and e.type=="pulse": local_pulses.append(e.duplicate(true))

func energy_event(row: Dictionary) -> void:
	super.energy_event(row)
	if s.card==&"B" and row.accepted and row.kind=="pulse":
		actual_payments.append([steps,row.actual,row.balance])

func live_chasers() -> Array:
	var ids := []
	for id in ["B.G1","B.G2"]:
		if s.combat.targets.has(id) and s.combat.targets[id].hp>0: ids.append(id)
	return ids

func record() -> void:
	super.record()
	if not s.boss or s.card!=&"B" or s.mission.status!="active": return
	var body = s.room.get_node("Cleaner")
	var p: Vector3=body.position
	var map := [s.grid.infected("B.A"),s.grid.infected("B.B"),s.grid.remaining("B.A").size(),s.grid.remaining("B.B").size()]
	if map!=last_map:
		map_samples.append([steps,"map",map.duplicate(),p,s.boss.phase,s.combat.hp,s.resources.energy])
		last_map=map
	if body.response_scale<0.5:
		had_inertia=true
		if not touches.has("inertia"): touches.inertia=[steps,p,body.response_scale]
	if s.boss.phase==3:
		var survivors:=live_chasers()
		if survivors.size()>inherited_chasers.size(): inherited_chasers=survivors
		var target: Vector3=s.combat.targets[BOSS_KEY].point
		if p.z<target.z-1.5 and absf(p.x-target.x)<2.3:
			nearest_rear=minf(nearest_rear,p.distance_to(target))
			contact_at_rear=maxi(contact_at_rear,s.combat.shots.size())
			if not touches.has("behind"): touches.behind=[steps,p,s.combat.shots.size(),survivors]
		if absf(p.x)>10.8 and absf(p.z)>9.0 and not touches.has("corner"):
			touches.corner=[steps,p,s.combat.shots.size(),survivors]
		if not s.boss.scan_origins.is_empty() and body.response_scale<0.5 and not touches.has("icy_scan"):
			touches.icy_scan=[steps,p,s.combat.shots.size(),survivors,s.resources.energy]
		if not s.boss.scan_origins.is_empty() and not touches.has("scan"):
			touches.scan=[steps,p,s.combat.shots.size(),survivors,s.resources.energy]
	minimum_energy=minf(minimum_energy,s.resources.energy)

func go_local(point: Vector2) -> bool:
	return await walk(point+Vector2(0,-22))

func paid_cleanse(zone: String) -> bool:
	for i in 480:
		if s.resources.energy>=30 and s.logic_seconds>=s.resources.pulse_ready: break
		if s.combat.failed: return false
		await tick()
	var before: int=local_pulses.size()
	var hp: int=s.combat.targets[BOSS_KEY].hp
	await tick(Vector2.ZERO,Vector3.ZERO,false,false,true)
	await tick()
	return check("实际支付的脉冲清净 "+zone,local_pulses.size()==before+1 and not s.grid.infected(zone)
			and actual_payments.size()==local_pulses.size() and actual_payments.back()[1]==-30
			and s.grid.remaining(zone).is_empty() and s.grid.infected("B.ROOT") and s.combat.targets[BOSS_KEY].hp==hp,
			[where(),last_map,local_pulses.back() if not local_pulses.is_empty() else {}])

func orbit(here: Vector2) -> Vector2:
	var next: Vector2=WAYPOINTS[orbit_index]
	if here.distance_to(next)<1.0:
		orbit_index=(orbit_index+1)%WAYPOINTS.size()
		next=WAYPOINTS[orbit_index]
	if s.boss.phase==3 and preserve_east and not touches.has("icy_scan"):
		var clock_at: float=s.logic_seconds-s.boss._cycle
		if clock_at>=1.4 and clock_at<=7.6: next=Vector2(6,3)
	if s.boss.phase==3 and (not preserve_east or touches.has("icy_scan")) and not touches.has("behind"):
		next=Vector2(0,-9)
	elif s.boss.phase==3 and (not preserve_east or touches.has("icy_scan")) and not touches.has("corner"):
		next=Vector2(12 if here.x>=0 else -12,-10.5 if here.y<0 else 10.5)
	var prefer := (next-here).normalized()
	var flights := []
	for shot: Dictionary in s.combat.shots.values():
		if shot.kind=="player": continue
		var p3: Vector3=s.combat._position(shot,s.logic_seconds)
		var p:=Vector2(p3.x,p3.z)
		if p.distance_to(here)<12: flights.append([p,Vector2(shot.dir.x,shot.dir.z)*float(shot.speed)])
	for key in live_chasers():
		var p3:Vector3=s.combat.targets[key].point
		var p:=Vector2(p3.x,p3.z)
		flights.append([p,p.direction_to(here)*3])
	var best := -INF
	var choice:=Vector2.ZERO
	for candidate in [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,
			Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var dir:Vector2=candidate.normalized()
		var ending:=here+dir*4.8
		var score:=2.3*dir.dot(prefer)+0.2*dir.dot(decision)
		score-=8*(maxf(0,absf(ending.x)-13.2)+maxf(0,absf(ending.y)-11.6))
		for pair in flights:
			var diff:Vector2=pair[0]-here
			var relative:Vector2=pair[1]-dir*7.5
			var at:=clampf(-diff.dot(relative)/maxf(0.0001,relative.length_squared()),0.015,0.8)
			var miss:float=(diff+relative*at).length()
			score-=14*maxf(1.65-miss,0)*(1.1-at)
		if score>best:
			best=score
			choice=dir
	return choice

func floor_fight() -> bool:
	seed_slot=flow.slot_info()
	if not check("五容量真实战前档",seed_slot.state=="checkpoint" and seed_slot.snapshot.checkpoint=="CP-BOSS" and seed_slot.snapshot.max_hp==5,seed_slot): return false
	if not press_button("继续游戏"): return false
	observe_room()
	if not await enter_arena(): return false
	if not check("两独立区域各29格",s.grid.remaining("B.A").size()==29 and s.grid.remaining("B.B").size()==29,last_map): return false
	if not await go_local(Vector2(-6,3)): return false
	if not check("真实进入伤害地面扣血",damage_sources.any(func(e): return e.sources.any(func(src):return str(src.target).begins_with("B.A/"))),damage_sources): return false
	if not await paid_cleanse("B.A"): return false
	if not check("仅清西区完整保留东区",s.grid.infected("B.B") and s.grid.remaining("B.B").size()==29,last_map): return false
	if not await go_local(Vector2(6,3)): return false
	if not check("东区实际惯性响应",had_inertia,touches): return false
	if not preserve_east and not await paid_cleanse("B.B"): return false
	var chase_health := {}
	for i in 20000:
		if flow.victory_locked or ui.page=="failure": break
		var body=s.room.get_node("Cleaner")
		var here:=Vector2(body.position.x,body.position.z)
		var target_id:=BOSS_KEY
		if s.combat.targets.has("B.protector") and s.combat.targets["B.protector"].hp>0: target_id="B.protector"
		if preserve_east and s.combat.targets.has("B.G1") and s.combat.targets["B.G1"].hp>0: target_id="B.G1"
		var target:Vector3=s.combat.targets[target_id].point
		var can_fire:bool=not (target_id==BOSS_KEY and s.boss.shielded())
		if s.boss.phase==3 and s.combat.targets[BOSS_KEY].hp<16 and (not touches.has("corner") or not touches.has("behind") or (preserve_east and not touches.has("icy_scan"))):
			can_fire=false
		# Fire when no surviving chaser occupies the current white-shot sightline.
		for id in live_chasers():
			if id==target_id: continue
			var center: Vector3 = s.combat.targets[id].point
			var path_point:=Geometry2D.get_closest_point_to_segment(Vector2(center.x,center.z),here,Vector2(target.x,target.z))
			if path_point.distance_to(Vector2(center.x,center.z))<1.8: can_fire=false
		chase_health.clear()
		for id in live_chasers(): chase_health[id]=s.combat.targets[id].hp
		board_persisted=board_persisted and not s.grid.infected("B.A") and s.grid.infected("B.B")==preserve_east
		if not phase_after_clean.has(s.boss.phase): phase_after_clean.append(s.boss.phase)
		if i%3==0: decision=orbit(here)
		await tick(decision,target,can_fire)
	return check("真实连续击败、残留 N04 无胜利前置、跨阶段保留主动净化范围",flow.completion_saved and flow.victory_locked
			and not chase_health.is_empty() and not inherited_chasers.is_empty() and phase_after_clean==[1,2,3]
			and touches.has("behind") and touches.has("corner") and touches.has("scan")
			and board_persisted and (not preserve_east or touches.has("icy_scan"))
			and not s.grid.infected("B.ROOT") and s.combat.hp>0,[where(),touches,chase_health,phase_after_clean,last_map])

func play() -> bool:
	preserve_east=mode=="floors-local"
	mode="readback"
	var ok:=await floor_fight()
	var report:=FileAccess.open(folder.path_join("floors.json"),FileAccess.WRITE)
	report.store_line(JSON.stringify(encode({"result":ok,"maps":map_samples,"encounters":touches,"damage":damage_sources,
			"pulse_receipts":actual_payments,"preserve_east":preserve_east,"pulses":local_pulses,"observed_phases":observed_phases,"actions":action_counts,"surviving_phase3":inherited_chasers,
			"nearest_rear":nearest_rear,"rear_projectiles":contact_at_rear,"minimum_energy":minimum_energy,"end":where()}),"  ",true,true))
	return ok
