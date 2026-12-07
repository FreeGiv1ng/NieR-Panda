extends "res://tools/p4_a/deployment_checks.gd"

## Isolated boundary inputs. The public campaign routes use normal paid input.
const Boss := preload("res://scripts/combat/panda_core.gd")
var displayed_frames := 0

func begin(name_: String) -> void:
	fresh(name_,"B")
	check(not s.start_boss(),"sealed before CP-BOSS")
	s.grid.mark_checkpoint("CP-BOSS","active")
	check(s.start_boss() and not s.start_boss(),"start once with active checkpoint")
	s.deployment.changed.connect(record)
	s.room.get_node("Cleaner").set_replay_enabled(true)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame
		s._physics_process(DT)
		var projectiles := []
		for b: Dictionary in s.combat.shots.values():
			projectiles.append([b.id,b.kind,b.pos,b.dir,b.speed,b.born,b.expires])
		var bodies := {}
		for id: String in s.combat.targets:
			var body: Dictionary = s.combat.targets[id]
			bodies[id] = [body.hp,body.pose,body.protector,body.radius]
		trace.store_line(JSON.stringify({"case":label,"step":s.physics_step,"at":s.logic_seconds,
				"phase":s.boss.phase,"protected":s.boss.shielded(),"status":s.mission.status,
				"hp":s.combat.hp,"energy":s.resources.energy,"root_infected":s.grid.infected("B.ROOT"),
				"bodies":bodies,"projectiles":projectiles,"deploy":s.deployment.snapshot()},"",true,true))

func hit(id: String, at: float, amount := 300) -> int:
	return Shots.player(s.combat,s.combat.targets[id].point+Vector3.UP*0.58,Vector3.RIGHT,at,16,amount)

func volley(module: String) -> Array:
	return events.filter(func(e): return e.type == "boss_action" and e.module == module)

func shot_rows(ids: Array) -> Array:
	return events.filter(func(e): return e.type == "shot" and e.id in ids)

func scan_expectations() -> Dictionary:
	return {"rounds":3,"interval":0.16,"speed":10.0}

func extra_cases() -> void:
	pass

func pattern_one() -> void:
	begin("B01 B02 complete first loop")
	s.combat.immunity_intervals.append(Vector2(0,20))
	await ticks(80)
	s.room.get_node("Cleaner").position = Vector3(8,0,9)
	await ticks(535)
	var directed := volley("B01")
	check(directed.size()==3 and shot_rows(directed[0].shots)[0].direction != shot_rows(directed[1].shots)[0].direction,"three separately aimed releases")
	for i in directed.size():
		var b: Dictionary = shot_rows(directed[i].shots)[0]
		check(absf(b.time-[1.0,1.45,1.9][i]) < 1e-9 and b.kind=="y" and b.speed==5,"B01 real Y time %d"%i)
	var rings := volley("B02")
	check(rings.size()==2 and absf(rings[0].time-4.2)<1e-9 and absf(rings[1].time-6.4)<1e-9,"B02 twice before 10s")
	for ring in rings:
		var rows := shot_rows(ring.shots)
		check(rows.size()==20,"20 real ring shots")
		var directions := {}
		for i in rows.size():
			directions[rows[i].direction] = true
			check(rows[i].kind==("y" if i%2==0 else "n") and rows[i].speed==5,"B02 alternating slot %d"%i)
		check(directions.size()==20,"ring has 20 distinct headings")

func phase_two(blocked: bool) -> void:
	if blocked:
		for i in 3:
			s.combat.add_target("occupied%d"%i,Boss.POINTS[i],0.45,1)
	var t: float = s.logic_seconds+0.004
	hit(s.boss.key,t)
	hit(s.boss.key,t)
	await ticks(2)
	check(s.boss.phase==2 and s.combat.targets[s.boss.key].hp==126 and s.boss.shielded(),"two simultaneous overkills truncate to first threshold")
	hit(s.boss.key,s.logic_seconds+0.002)
	await ticks(66)
	if blocked:
		await ticks(210)
		check(s.deployment.pending.has(Boss.PROTECTOR) and s.deployment.pending[Boss.PROTECTOR].state=="waiting" and not s.combat.targets.has(Boss.PROTECTOR),"all three occupied beyond ordinary wave timeout: reservation retained")
		check(s.combat.targets[s.boss.key].hp==126 and not is_finite(s.boss.next_fire),"wait remains immune with no phase attack or N04 clock")
		# Removing real fixture obstruction by shooting it leaves only alternate #3.
		hit("occupied2",s.logic_seconds+0.002)
		await ticks(75)
	check(s.combat.targets.has(Boss.PROTECTOR) and s.combat.targets[Boss.PROTECTOR].point==Boss.POINTS[2 if blocked else 0],"source activates at first legal authored position")
	check(s.boss.shielded() and s.combat.targets[s.boss.key].hp==126 and s.mission.required.has_all([s.boss.key,Boss.PROTECTOR]),"active source protects and is enrolled")

func break_shield() -> void:
	var t: float = s.logic_seconds+0.004
	hit(Boss.PROTECTOR,t)
	hit(s.boss.key,t)
	await ticks(2)
	check(not s.boss.shielded() and s.boss.phase==2 and s.combat.targets[s.boss.key].hp==126,"killing source still shields simultaneous Boss contact")
	hit(s.boss.key,s.logic_seconds+0.004)
	await ticks(2)
	check(s.boss.phase==3 and s.combat.targets[s.boss.key].hp==54,"subsequent overkill truncates to second threshold")
	check(s.deployment.pending.is_empty(),"all remaining II deployment requests cancelled")

func pattern_two_three() -> void:
	begin("B04 held aim B03 B05 locked lines optional two N04")
	s.combat.immunity_intervals.append(Vector2(0,60))
	await phase_two(false)
	await ticks(87)
	s.room.get_node("Cleaner").position = Vector3(10,0,8)
	await ticks(553)
	var a := volley("B04a")
	var b := volley("B04b")
	check(a.size()==1 and b.size()==1 and a[0].shots.size()==5 and b[0].shots.size()==4,"two authored fans")
	var front := shot_rows(a[0].shots)
	var back := shot_rows(b[0].shots)
	var align: Vector3 = (back[1].direction+back[2].direction).normalized()
	check(align.dot(front[2].direction)>0.99999,"second fan retains first heading despite relocation")
	check(s.deployment.actors.has_all(["B.G1","B.G2"]) and s.deployment.actors.size()==3,"exactly two finite perimeter births")
	check(volley("B01").size()==3 and volley("B02").size()==1,"phase II aimed triple and mixed ring")
	var residue := s.combat.shots.keys().filter(func(id): return s.combat.shots[id].kind!="player")
	await break_shield()
	check(residue.any(func(id): return s.combat.shots.has(id)),"live prior shots retained across threshold")
	check(s.combat.targets["B.G1"].hp==1 and s.combat.targets["B.G2"].hp==1,"prior actors retained")
	var third: float = events.filter(func(e): return e.type=="boss_phase" and e.phase==3)[0].time
	await ticks(353)
	check(not s.boss.scan_charging and s.boss.scan_origins.size()==3,"B05 charge ends and paths visible before first bullet")
	var paths := s.boss.scan_origins.duplicate()
	var heading: Vector3 = s.boss.scan_direction
	s.room.get_node("Cleaner").position = Vector3(-9,0,8)
	await ticks(285)
	var arms := volley("B03")
	check(arms.size()==10,"half-open B03 interval yields ten rounds")
	for i in arms.size():
		var row_: Dictionary = arms[i]
		check(row_.shots.size()==4 and absf(row_.time-third-0.8-i*0.3)<1e-8,"four-arm B03 round %d"%i)
	var scans := volley("B05")
	var scan := scan_expectations()
	check(scans.size()==scan.rounds and not s.boss.scan_charging and s.boss.scan_origins.is_empty(),"B05 clears forecasts after final round")
	for i in scans.size():
		var rounds := shot_rows(scans[i].shots)
		check(rounds.size()==3 and absf(scans[i].time-third-7.0-i*scan.interval)<1e-8,"B05 round %d"%i)
		for j in rounds.size():
			var shot_: Dictionary = rounds[j]
			check(shot_.position==paths[j] and shot_.direction.dot(heading)>0.99999 and shot_.speed==scan.speed and shot_.kind==("n" if j==1 else "y"),"B05 actual bullet follows locked lane %d"%j)
	check(absf(paths[0].distance_to(paths[1])-1.8)<1e-5 and absf((paths[0]-paths[1]).dot(heading))<1e-5,"actual parallel lane spacing")
	hit(s.boss.key,s.logic_seconds+.004)
	await ticks(5)
	check(s.boss.victory_earned() and event_count("mission_terminal")==1 and s.mission.reason=="core_defeated","unique win with living N04")
	check(s.combat.shots.is_empty() and s.grid.infected("B.ROOT"),"threats stopped; root awaits run authority")
	check(s.resources.clock==s.mission.terminal_at and s.logic_seconds==s.mission.terminal_at and not s.resources.active,"actual terminal instant freezes resource and motion clocks")

func final_tie() -> void:
	begin("D07 fallback and same-instant final defeat")
	await phase_two(true)
	await break_shield()
	var t: float = s.logic_seconds+.007
	s.combat.set_life(1,5)
	s.combat.spawn_shot("n",s.room.get_node("Cleaner").position,Vector3.FORWARD,t,0)
	hit(s.boss.key,t)
	await ticks(3)
	check(s.combat.failed and s.mission.status=="failure" and s.mission.reason=="player_dead" and not s.boss.victory_earned(),"same-instant player and Boss death loses")
	check(s.grid.infected("B.ROOT") and event_count("mission_terminal")==1,"failure retains root")

func foreign(blocked: bool) -> void:
	begin("D06 foreign N comparison "+str(blocked))
	s.boss.block_foreign_shots=blocked
	s.room.get_node("Cleaner").position=Vector3(7,0,-2)
	var source := {"key":"fixture/N01","kind":"N01","required":false,
			"overrides":{"first":0.1,"period":10.0,"pattern":"N"}}
	check(s.deployment.request_wave(source,[Vector3(-3,0,-2)],0,0.2,2.0),"isolate one actual foreign shooter")
	await ticks(26)
	var fired := s.combat.shots.values().filter(func(p):return p.get("source_key","")=="fixture/N01")
	check(fired.size()==1 and fired[0].kind=="n" and fired[0].dir.dot(Vector3.RIGHT)>0.99999,"N01 fired across core")
	var b: int = fired[0].id
	await ticks(44)
	check(s.combat.shots.has(b)!=blocked and event_count("core_block")==int(blocked),"foreign shot actual crossing/absorption")
	check(s.combat.targets[s.boss.key].hp==180,"foreign shot has no Boss damage")

func phase_edges() -> void:
	begin("right endpoint phase transition cancels coincident old B01")
	s.combat.immunity_intervals.append(Vector2(0,20))
	await ticks(59)
	hit(s.boss.key,1.0)
	await ticks(4)
	check(s.boss.phase==2 and volley("B01").is_empty(),"endpoint: first phase B01 cancelled by same-instant threshold")
	check(s.deployment.pending.has(Boss.PROTECTOR) and s.deployment.pending[Boss.PROTECTOR].state=="warning","same-instant change reschedules actual source")
	await ticks(57)
	var t: float = s.logic_seconds + 0.005
	hit(s.boss.key,t)
	hit(Boss.PROTECTOR,t+0.00000008)
	hit(s.boss.key,t+0.00000012,1)
	await ticks(2)
	check(s.boss.phase==2 and s.combat.targets[s.boss.key].hp==125,"first later anchored instant eligible, no chained tolerance after source death")
	var t2: float = s.logic_seconds+0.005
	hit(s.boss.key,t2)
	hit(s.boss.key,t2,10)
	await ticks(2)
	check(s.boss.phase==3 and s.combat.targets[s.boss.key].hp==54,"same-instant overflow does not spill into III")
	check(s.deployment.pending.is_empty() and not s.deployment.actors.has("B.G1"),"two future N04 reservations cancelled before first warning")

func ground() -> void:
	begin("two optional I29 and protected root")
	check(s.grid.remaining("B.A").size()==29 and s.grid.remaining("B.B").size()==29,"independent 29-cell zones")
	s.combat.request_pulse(s.logic_seconds+0.005,Vector3(-2.5,0,5))
	await ticks(2)
	check(not s.grid.infected("B.A") and s.grid.infected("B.B") and s.grid.infected("B.ROOT"),"clean one hazard while root and second remain")
	await phase_two(false)
	s.combat.request_pulse(s.logic_seconds+0.005,Vector3(2.5,0,5))
	await ticks(2)
	check(not s.grid.infected("B.B") and not s.grid.infected("B.A") and s.boss.shielded() and s.combat.targets[s.boss.key].hp==126,"both optional zones clean without unlocking shield or damaging core")
	await break_shield()
	check(s.grid.infected("B.ROOT") and not s.grid.infected("B.B") and not s.grid.infected("B.A"),"prior cleanses persist through III without reinfection")

func fourth_point_comparison() -> void:
	begin("D07 comparison only: prevalidated fourth point after three seconds")
	for i in 3:
		s.combat.add_target("occupied%d"%i,Boss.POINTS[i],0.45,1)
	hit(s.boss.key,s.logic_seconds+0.004)
	await ticks(183)
	check(s.boss.shielded() and s.deployment.pending[Boss.PROTECTOR].state=="waiting","still waiting on three original points")
	# Fixture-only alternative. The live room's authored points stay identical.
	var fallback:=Vector3(7,0,5)
	s.deployment.pending[Boss.PROTECTOR].points.append(fallback)
	await ticks(20)
	check(not s.combat.targets.has(Boss.PROTECTOR) and s.deployment.pending[Boss.PROTECTOR].state=="warning","comparison also needs complete safety telegraph")
	await ticks(58)
	check(s.combat.targets[Boss.PROTECTOR].point==fallback and s.boss.shielded(),"fourth point real source activates safely")

func module_scene(module: String) -> void:
	begin("isolated complete module "+module)
	s.combat.immunity_intervals.append(Vector2(0,60))
	if module=="B02":
		s.boss.ring_pattern="round"
		s.boss.ring_offset_degrees=9.0
	if module in ["B03","B04","B05"]:
		await phase_two(false)
	if module in ["B03","B05"]:
		await break_shield()
	await ticks({"B01":119,"B02":394,"B03":237,"B04":140,"B05":454}[module])
	match module:
		"B01":
			check(volley("B01").size()==3 and volley("B01").all(func(r): return r.shots.size()==1),"B01 three single releases")
		"B02":
			var rings:=volley("B02")
			var a:=shot_rows(rings[0].shots)
			var b:=shot_rows(rings[1].shots)
			check(a.size()==20 and b.size()==20 and a.all(func(row):return row.kind=="y") and b.all(func(row):return row.kind=="n"),"configured entire rings alternate")
			check(absf(a[0].direction.angle_to(b[0].direction)-deg_to_rad(9))<0.00001,"configured next ring rotates nine degrees")
		"B03":
			var arms:=volley("B03")
			var first:=shot_rows(arms[0].shots)
			var second:=shot_rows(arms[1].shots)
			check(arms.size()==10 and first.size()==4 and absf(first[0].direction.angle_to(second[0].direction)-deg_to_rad(13.5))<0.00001,"B03 real 45-degree-per-second spin")
		"B04":
			check(volley("B04a")[0].shots.size()==5 and volley("B04b")[0].shots.size()==4,"B04 complete fan pair")
		"B05":
			var scans:=volley("B05")
			var expected: int = scan_expectations().rounds
			var message := "B05 actual nine shots and forecast retirement" if expected == 3 else "B05 actual thirty-three shots and forecast retirement"
			check(scans.size()==expected and scans.all(func(r):return r.shots.size()==3) and s.boss.scan_origins.is_empty(),message)

func run() -> void:
	var dest := OS.get_cmdline_user_args()[0]
	trace=FileAccess.open(dest.path_join("trace.jsonl"),FileAccess.WRITE)
	process_frame.connect(func(): displayed_frames+=1)
	var modules := ["B01","B02","B03","B04","B05"]
	var args:=OS.get_cmdline_user_args()
	if args.size()>1 and args[1].begins_with("--module="):
		var module:=args[1].trim_prefix("--module=")
		if module not in modules:
			quit(2)
			return
		await module_scene(module)
	else:
		await pattern_one()
		await pattern_two_three()
		await final_tie()
		await phase_edges()
		await ground()
		await fourth_point_comparison()
		await foreign(false)
		await foreign(true)
		for module: String in modules:
			await module_scene(module)
		await extra_cases()
	s.stop()
	s.free()
	trace.close()
	var f:=FileAccess.open(dest.path_join("results.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"engine":Engine.get_version_info().string,"checks":checks,"failed":failures,"displayed_frames":displayed_frames},"  ",true,true))
	f.close()
	print("Boss boundary checks ",checks.size()," failed ",failures)
	quit(int(failures>0))
