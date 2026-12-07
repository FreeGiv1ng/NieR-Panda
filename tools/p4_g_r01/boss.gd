extends "res://tools/p4_g/boss_checks.gd"


func scan_expectations() -> Dictionary:
	return {"rounds":11,"interval":0.032,"speed":30.0}


func locked_scan(name_: String) -> void:
	begin(name_)
	s.combat.immunity_intervals.append(Vector2(0,6.8))
	s.room.get_node("Cleaner").position = Vector3(0,0,10)
	await phase_two(false)
	await break_shield()
	for i in 360:
		if not s.boss.scan_origins.is_empty():
			break
		await ticks(1)
	check(s.boss.scan_origins.size()==3 and volley("B05").is_empty(),"actual lock before sweep")


func release_ids() -> Array:
	var ids := []
	for row: Dictionary in volley("B05"):
		ids.append_array(row.shots)
	return ids


func contacts(ids: Array, kind: String) -> Array:
	return events.filter(func(e): return e.type==kind and e.get("id") in ids and e.get("part")=="player_hurt")


func extra_cases() -> void:
	await locked_scan("B05 production clock · same-time cancellation, pulse and wall")
	var points: Array = s.boss.scan_origins.duplicate()
	var heading: Vector3 = s.boss.scan_direction
	var at: float = s.boss.next_fire
	s.room.get_node("Cleaner").position = Vector3(7,0,9)
	var white_y := Shots.player(s.combat,points[0],heading,at,16,1)
	var white_n := Shots.player(s.combat,points[1],heading,at,16,1)
	s.combat.request_pulse(at,points[2]+Vector3(4.6,0,0))
	await ticks(196)
	var releases := volley("B05")
	var ids := release_ids()
	var first: Array = releases[0].shots
	var cancels := events.filter(func(e): return e.type=="cancel" and e.id in [white_y,white_n])
	var clears := events.filter(func(e): return e.type=="pulse" and absf(e.time-at)<1e-8)
	check(ids.size()==33 and shot_rows(ids).size()==33,"all thirty-three identities born through CombatWorld")
	check(cancels.size()==1 and cancels[0].id==white_y and cancels[0].other==first[0]
		and cancels[0].initial_overlap_or_touch and absf(cancels[0].time-at)<1e-8,"Y cancellation at simultaneous actual birth, N remains")
	check(clears.size()==1 and first[2] in clears[0].cleared_ids and first[1] not in clears[0].cleared_ids,"same-time pulse clears the newborn Y only")
	var wall_exits := events.filter(func(e): return e.type=="exit" and e.id in ids and e.reason=="wall")
	check(wall_exits.size()==31 and wall_exits.any(func(e): return e.id==first[1]),"each unconsumed fast projectile sweeps into an actual wall")
	check(absf(releases[10].time-at-0.32)<1e-8 and s.boss.scan_origins.is_empty(),"forecast ends directly after the authored final release")

	await locked_scan("B05 production clock · continuous hurt contacts")
	await ticks(135)
	ids = release_ids()
	var damage := events.filter(func(e): return e.type=="damage" and e.sources.any(func(source): return source.shot in ids))
	var immune := contacts(ids,"immune")
	check(ids.size()==33 and damage.size()==1 and damage[0].sources.size()==1
		and damage[0].sources[0].shot==volley("B05")[0].shots[1]
		and damage[0].time>volley("B05")[0].time and s.combat.hp==4,"swept contact hits once, without tunnelling or immunity stacking")
	check(immune.size()>=10 and immune.all(func(e): return e.relative_velocity.length()>29.9),"subsequent N contacts respect the actual hurt protection")

	await locked_scan("B05 production clock · birth overlapping player")
	var start: Vector3 = s.boss.scan_origins[0]
	s.room.get_node("Cleaner").position = Vector3(start.x,0,start.z)
	at = s.boss.next_fire
	while release_ids().is_empty():
		await ticks(1)
	var first_y: int = release_ids()[0]
	var overlap := contacts([first_y],"contact")
	check(overlap.size()==1 and overlap[0].initial_overlap_or_touch and absf(overlap[0].time-at)<1e-8
		and s.combat.hp==4, "a real first Y born over the player settles that physical contact immediately")

	await locked_scan("B05 production clock · live dash across the first arrivals")
	at = s.boss.next_fire
	while s.logic_seconds < at+0.31:
		await ticks(1)
	var player = s.room.get_node("Cleaner")
	player.set_replay_input(Vector2.RIGHT,Vector2.ZERO,false,false,true)
	await ticks(1)
	player.set_replay_input(Vector2.ZERO,Vector2.ZERO,false,false,false)
	await ticks(75)
	ids = release_ids()
	check(not contacts(ids,"immune").is_empty() and s.combat.hp==5 and s.resources.energy<100,
		"paid dash crosses a real high-speed shot contact without damage")

	await locked_scan("B05 production clock · terminal cancels the rest of the burst")
	at = s.boss.next_fire
	while release_ids().size() < 9:
		await ticks(1)
	var born := release_ids()
	check(born.size()==9 and s.boss.scan_origins.size()==3 and not s.combat.shots.is_empty(),
		"three real rounds in flight while warning remains locked")
	hit(s.boss.key,at+0.08)
	await ticks(40)
	check(release_ids()==born and s.boss.scan_origins.is_empty() and not is_finite(s.boss.next_fire)
		and s.boss.victory_earned() and s.combat.shots.is_empty() and not s.resources.active,
		"terminal prevents unissued rounds and clears threats and resource ledger")
