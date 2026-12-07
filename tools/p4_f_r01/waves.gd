extends "res://tools/p4_a/deployment_checks.gd"

const Guard := preload("res://scripts/levels/p4_e_guard.gd")
const NODE := Vector3(0,0.58,4)
var blocked_floor := {"id":"fixture/closed", "polygon":PackedVector2Array([
	Vector2(-10,-8), Vector2(10,-8), Vector2(10,8), Vector2(-10,8)])}
var peak_slots := 0
var displayed_frames := 0

func begin(name_: String, room: String, blocked := false) -> bool:
	fresh(name_,room)
	s.room.get_node("Cleaner").set_replay_enabled(true)
	Guard.prepare(s)
	if blocked: s.combat.walls.append(blocked_floor)
	var started := Guard.start_waves(s)
	check(started,"production sequence starts")
	if not started: return false
	s.deployment.changed.connect(record)
	s.resources.recorded.connect(func(ev):
		var row: Dictionary = ev.duplicate(true)
		row.session_id = "session"
		record({"type":"receipt","row":row}))
	peak_slots = 0
	record({"type":"start","room":room,"deployment":s.deployment.snapshot(),"mission":s.mission.export_state(s.logic_seconds)})
	return true

func step(n: int) -> void:
	for _i in n:
		await physics_frame
		s._physics_process(DT)
		var shots := []
		for b: Dictionary in s.combat.shots.values():
			shots.append([b.id,b.kind,b.pos,b.dir,b.born,b.expires])
		var targets := {}
		var slots := 0
		for key: String in s.combat.targets:
			var body: Dictionary = s.combat.targets[key]
			slots += int(body.hp>0)
			targets[key] = [body.pose,body.hp,body.protector]
		for row_: Dictionary in s.deployment.pending.values():
			slots += int(row_.state=="warning")
		peak_slots = maxi(slots,peak_slots)
		trace.store_line(JSON.stringify({"case":label,"step":s.physics_step,"at":s.logic_seconds,
			"hp":s.combat.hp,"balance":s.resources.energy,"position":s.room.get_node("Cleaner").position,
			"mission":s.mission.export_state(s.logic_seconds),"expected":s.mission.expected,
			"supply":s.mission.supply_active,"target_poses_hp_protection":targets,"shots":shots,
			"slots":slots,"deployment":s.deployment.snapshot()},"",true,true))

func hit(id: String, at: float) -> void:
	Shots.player(s.combat,s.combat.targets[id].pose.origin+Vector3.UP*0.58,Vector3.RIGHT,at,16,20)

func clear_live(at: float, except := "") -> void:
	for id: String in s.combat.targets:
		if s.combat.targets[id].hp>0 and id!=except:
			hit(id,at)

func guard(tie: bool) -> void:
	if not begin("guard last clear node tie" if tie else "guard variable absolute terminal", "R5",not tie): return
	if not tie:
		await step(1830)
		check(s.combat.targets.is_empty() and s.mission.status=="active" and s.mission.wave_index==1
			and s.deployment.pending.size()==4 and not is_finite(s.mission.deadline),
			"30.5 seconds with no safe birth cannot finish or drop any reservation")
		s.combat.walls.erase(blocked_floor)
		await step(75)
	else:
		await step(56)
	for wave in 3:
		var at: float = s.logic_seconds+0.004
		check(s.mission.wave_index==wave+1 and s.mission.required.size()==[4,9,15][wave],
			"wave %d enrolled all authored identities"%[wave+1])
		check(s.deployment.pending.is_empty(),"all held spawns resolved")
		if wave==2 and tie:
			for i in 6: s.combat.spawn_shot("n",NODE,Vector3.FORWARD,at,0,1,1,false,true)
		clear_live(at)
		await step(2)
		if wave<2:
			var started: Array = events.filter(func(e):return e.type=="wave_started" and e.wave==wave+2)
			check(started.size()==1 and absf(started[0].time-at)<0.000001,"next wave warning reservations start on last death instant")
			check(s.deployment.pending.size()==wave+5 and s.mission.status=="active","next wave remains active before first birth")
			await step(55)
	check(peak_slots==6,"six total live bodies and held warnings")
	check(s.mission.status==("failure" if tie else "success") and s.mission.reason==("node_destroyed" if tie else "guard_waves_completed"),
		"real tied node death wins, otherwise complete third clear wins")
	check(event_count("mission_terminal")==1 and s.mission.integrity==(0 if tie else 6) and not s.mission.supply_active,
		"single terminal stops supply at actual integrity")
	if not tie: check(s.mission.terminal_at>32 and s.mission.guard_started_at==0,"success uses measured absolute time beyond old deadline")

func side() -> void:
	if not begin("side shield copy and delayed six-slot deployment","R5-S"): return
	await step(56)
	var at: float = s.logic_seconds+0.003
	hit("R5-S.W1.2",at)
	await step(2)
	check(s.combat.targets["R5-S.W1.2"].hp==1,"protected gun takes zero while source survives")
	clear_live(s.logic_seconds+0.003)
	await step(57)
	check(s.mission.wave_index==2 and s.mission.required.size()==11,"real shield death and first clear permit six new bodies")
	var source := "R5-S.W2.1"
	var child := "@copy/"+source+"/1"
	await step(115)
	check(s.deployment.pending.has(child) and s.deployment.pending[child].state=="waiting" and s.deployment.room_count==0,
		"live six defer copy without spending room budget")
	clear_live(s.logic_seconds+0.003,source)
	await step(80)
	check(s.deployment.room_count==1 and s.mission.required.has(child),"safe delayed first child enrolled after slot release")
	await step(180)
	check(s.deployment.room_count==2 and s.mission.required.size()==13,"second real child completes finite copy budget")
	hit(source,s.logic_seconds+0.004)
	await step(2)
	check(s.mission.status=="active","both mandatory offspring keep exit locked after source death")
	clear_live(s.logic_seconds+0.004)
	await step(2)
	check(s.mission.status=="success" and s.mission.reason=="goals_completed" and s.mission.integrity==6 and peak_slots==6,
		"all necessary side actors settle with no guard or countdown")

func point_loss() -> void:
	if not begin("real warning point occupied before birth","R5"): return
	await step(2)
	var player = s.room.get_node("Cleaner")
	player.position = Vector3(0,0,-6)
	await step(54)
	check(not s.combat.targets.has("R5.W1.1") and s.deployment.pending["R5.W1.1"].point!=player.position and
		s.deployment.pending["R5.W1.1"].state=="warning","player occupation prevents birth and restarts telegraph on alternate point")
	clear_live(s.logic_seconds+0.002)
	await step(2)
	check(s.mission.wave_index==1 and s.mission.required.size()==3,"three deaths with required reservation still pending do not advance")
	await step(55)
	check(s.mission.required.has("R5.W1.1") and event_count("point_lost")>=1,"replacement point completes full safe warning")

func run() -> void:
	var dest := OS.get_cmdline_user_args()[0]
	trace=FileAccess.open(dest.path_join("trace.jsonl"),FileAccess.WRITE)
	process_frame.connect(func(): displayed_frames += 1)
	await guard(false)
	await guard(true)
	await point_loss()
	await side()
	s.stop()
	s.free()
	trace.close()
	var f := FileAccess.open(dest.path_join("results.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"engine":Engine.get_version_info().string,"checks":checks,"failed":failures,"displayed_frames":displayed_frames},"  ",true,true))
	f.close()
	print("Wave checks ",checks.size()," failed ",failures)
	quit(int(failures>0))
