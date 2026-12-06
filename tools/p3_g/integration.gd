extends "res://tools/p3_f/chain_checks.gd"

const Shield := preload("res://assets/models/p2_c/block_shield.tscn")
const Parts := preload("res://scripts/combat/parts.gd")
var receipts: Array = []
var observations: Array = []
var shield: Node3D
var shield_shapes := {}
var last_cut := ""


# JSON.stringify on a Vector uses its display string. Expand the geometry
# first so every component, including a finite-height contact, survives.
func values(v: Variant) -> Variant:
	if v is Vector3:
		return [v.x,v.y,v.z]
	if v is Vector2 or v is Vector2i:
		return [v.x,v.y]
	if v is Transform3D:
		return [values(v.origin),values(v.basis.x),values(v.basis.y),values(v.basis.z)]
	if v is Array:
		return v.map(values)
	if v is Dictionary:
		var out_row := {}
		for k in v:
			out_row[k] = values(v[k])
		return out_row
	return v


func record(kind: String, row: Dictionary) -> void:
	if kind=="physics":
		row["task"] = session.mission.export_state(session.logic_seconds)
		row["objects"] = {}
		for id: String in session.combat.targets:
			var target: Dictionary = session.combat.targets[id]
			row.objects[id] = [target.pose,target.hp]
		row["checkpoint"] = last_cut
		row["dash_until"] = session.room.get_node("Cleaner").dash_until
		row["protection_end"] = session.combat.protected_until if is_finite(session.combat.protected_until) else -1
		row["pulse_ready"] = session.resources.pulse_ready
	super.record(kind,values(row))


func on_lifecycle(kind: StringName,owner: int,gen: int,seq: int,step_id: int,at: float) -> void:
	super.on_lifecycle(kind,owner,gen,seq,step_id,at)
	if kind == &"session_ready":
		record("room_ready",{"generation":gen,"card":session.card,"position":session.room.get_node("Cleaner").position,
			"hp":session.combat.hp,"max_hp":session.combat.max_hp,"energy":session.resources.energy})
		session.combat.resolved.connect(func(event): observations.append(event.duplicate(true)))
		session.resources.recorded.connect(func(event):
			var row: Dictionary = event.duplicate(true)
			row.erase("session_id")
			receipts.append(row))


func tick(move := Vector2.ZERO,pulse := false,dash := false,fire := false) -> void:
	if is_instance_valid(shield) and session.combat.targets.has("training_shield"):
		var t: float = session.logic_seconds+DT
		shield.rotation.y = PI/2 + t*1.8
		session.combat.targets.training_shield.next_pose = shield.transform
	await super.tick(move,pulse,dash,fire)


func count_event(key: String) -> int:
	return observations.filter(func(row): return row.type==key).size()


func combat_room_one() -> void:
	await next("R1")
	var p := session.room.get_node("Cleaner")
	shield = Shield.instantiate()
	session.room.add_child(shield)
	shield.position = p.position+Vector3.RIGHT*4
	shield.rotation.y = PI/2
	shield_shapes = Parts.read_parts(shield)
	session.combat.add_parts_target("training_shield",shield_shapes,shield.transform,2)
	session.mission.enroll("training_shield",session.combat.targets)
	session.mission.seal_roster()
	session.combat.spawn_shot("y",p.position+Vector3(2,0.58,0),Vector3.LEFT,0.0,3.0)
	for i in 135:
		await tick(Vector2.ZERO,false,false,true)
	ck("cancel in same room as rotating real target",count_event("cancel")>=1)
	for part in ["white","black"]:
		ck("paid shots struck rotating "+part,observations.any(func(e): return e.type=="target_hit" and e.part==part and e.target_angular_velocity.length()>0))
	ck("true target death before files",count_event("target_death")==1 and session.mission.status=="active")
	# Independent life and resource checks before any awarded graze.
	session.combat.spawn_shot("n",p.position,Vector3.RIGHT,session.logic_seconds,0.0,2)
	await tick()
	session.combat.spawn_shot("n",p.position,Vector3.BACK,session.logic_seconds,0.0,1,0.2)
	await tick()
	ck("two incoming shots, one applied damage under protection",session.combat.hp==3 and count_event("damage")==1)
	await tick(Vector2.UP,false,true)
	for i in 12: await tick()
	ck("dash ended at zero release velocity",p.dash_until<session.logic_seconds and p.motion_velocity.is_zero_approx())
	await cleanse(-3,-7.85)
	await cleanse(-4,1)
	await cleanse(5,-3)
	ck("zero-graze combat, dash and three paid pulses complete goals",count_event("graze_reward")==0 and session.grid.room_terminal("R1")=="success" and session.grid.function_state("H-01")=="ready")
	await next("LINK-02")
	await walk(-3,0)
	ck("H restored one of two lost HP",session.combat.hp==4 and session.grid.function_state("H-01")=="spent")


func infected_room_two() -> void:
	await next("R2")
	await walk(-4,0)
	ck("continuous entry caused actual ground injury",session.combat.hp==3)
	await walk(4,1)
	var p := session.room.get_node("Cleaner")
	ck("inertia cell sampled by real motion",p.response_scale<1 and session.grid.floor_at("R2",p.position)==2)
	await tick(Vector2.RIGHT,true)
	ck("paid pulse restores same-step response",p.response_scale==1.0 and session.grid.floor_at("R2",p.position)==0)
	await settle_empty_roster()
	ck("success stops surviving damage cells",session.grid.infected("R2.A") and session.grid.floor_cells("R2",1).is_empty())
	await next("LINK-03")


func infected_room_three() -> void:
	await next("R3")
	# All three payment locations are reached by normal motion. The isolated
	# schedule aligns one spread with the actual next input for DEC-117.
	await cleanse(-6,3)
	await cleanse(6,3)
	await walk(-7,-5)
	while session.logic_seconds<session.resources.pulse_ready or session.resources.energy<30:
		await tick()
	session.mission.seal_roster()
	session.mission.next_spread = session.logic_seconds
	var start := observations.size()
	await tick(Vector2.ZERO,true)
	await tick()
	var types := observations.slice(start).map(func(e):return e.type)
	ck("D04 spread then cleanse then terminal",types.has("reinfection") and types.find("reinfection")<types.find("infection_pulse") and types.find("infection_pulse")<types.find("mission_terminal"))
	ck("four of five true at lock, source remains infected",session.mission.progress()==80 and session.grid.infected("R3.S") and not session.grid.source_active("R3") and session.mission.gate_open())
	await next("REST")


func guard_room() -> void:
	await through_process()
	var p := session.room.get_node("Cleaner")
	var w := session.combat
	var now := session.logic_seconds
	var previous_grazes := count_event("graze_reward")
	w.spawn_shot("n",p.position+Vector3(-2,0.58,0.94),Vector3.RIGHT,now,4,1,1.0)
	w.spawn_shot("y",p.position+Vector3(1.8,0.58,0),Vector3.LEFT,now,3)
	w.spawn_shot("n",Vector3(0,0.58,4),Vector3.LEFT,now,0,1,1.0,true,true,"guardian")
	for i in 53:
		await tick(Vector2.ZERO,false,false,i<3)
	ck("living guardian takes qualified orb",session.mission.integrity==5)
	ck("a different pass earns once",count_event("graze_reward")==previous_grazes+1)
	ck("resource supply coexists with attack",receipts.any(func(e):return e.kind=="supply" and e.actual>0))
	for i in 1750: await tick()
	ck("guardian deadline closes supply and projectiles",session.mission.terminal_at==30 and session.mission.gate_open() and not session.mission.supply_active and session.combat.shots.is_empty())
	await next("LINK-05")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	trace = FileAccess.open(out.path_join("trace.jsonl"),FileAccess.WRITE)
	root.add_child(session)
	session.lifecycle.connect(on_lifecycle)
	var spec := Space.new()
	spec.card = "STORY"
	session.start(spec,7320)
	flow = Flow.new(session,str(args[1]).path_join("g-chain"))
	flow.resolved.connect(func(kind,gen,at,detail):
		if kind in [&"checkpoint_committed",&"checkpoint_restored"]: last_cut = detail.id
		record("recovery",{"event":kind,"generation":gen,"time":at,"detail":detail}))
	flow.acknowledge_story()
	case_name = "continuous zero-graze start"
	if not await store_cp("CP-01"):
		return
	await combat_room_one()
	case_name = "hazards and D04"
	await infected_room_two()
	await infected_room_three()
	case_name = "resource checkpoint and recovery"
	if not await store_cp("CP-02"):
		return
	var checkpoint := snapshot_event("pre-crystal")
	await take_crystal()
	await guard_room()
	if not await open_cp("CP-03"):
		return
	if not prerequisite("skip CP03 keeps CP02 by fingerprint",flow.skip() and flow.slot_info().fingerprint==checkpoint.fingerprint):
		return
	await next("R6")
	var before := session.generation
	var stale = session.resources
	await tick(Vector2.RIGHT,false,true,true)
	flow.pause()
	if not prerequisite("active retry restores previous cutoff",flow.retry() and session.card==&"REST" and session.generation>before):
		return
	ck("F capacity, pickup and file roll back together",session.combat.max_hp==5 and session.grid.infected("REST.F") and session.grid.function_state("Capacity")=="locked")
	ck("new generation has correct H, balance and no old dash/shot",session.grid.function_state("H-01")=="spent" and session.resources.energy==100 and session.combat.shots.is_empty() and session.room.get_node("Cleaner").dash_until<0)
	ck("old account closed",not stale.request("shot",stale.clock))
	snapshot_event("post-retry")
	await tick()
	session.stop()
	record("cleanup",{"last_cut":last_cut,"events":history})
	trace.close()
	var file := FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"steps":steps,"display_frames":frames,
		"totals":{"paid":receipts.filter(func(e):return e.kind in ["shot","pulse","dash"] and e.accepted).size(),
		"shots":count_event("shot"),"exits":count_event("exit"),"grazes":count_event("graze_reward"),
		"node_hits":count_event("node_hit"),"terminals":count_event("mission_terminal")}},"\t",true,true))
	file.close()
	session.free()
	print("P3G_INTEGRATION ",checks.size()," checks; ",steps," steps; failures=",failures)
	quit(int(not failures.is_empty()))
