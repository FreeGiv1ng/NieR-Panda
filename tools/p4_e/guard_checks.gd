extends "res://tools/p3_e/mission_trials.gd"

const Guard := preload("res://scripts/levels/p4_e_guard.gd")
const Area := preload("res://scripts/levels/p4_b_space.gd")
var deployments := []
var fired := {}


func close_case() -> void:
	if session.active():
		session.stop()
	if not journal.is_empty():
		trace.store_line(JSON.stringify(serial({"closed_case":scenario,"events":journal}),"",true,true))
		journal.clear()


func fresh(card: String, label: String, start: Vector3) -> void:
	close_case()
	await super.fresh(card,label,start)


func begin(label: String, position: Vector3, expanded := true, node_first := false, blocking_b := true) -> void:
	await fresh("R5", label, position)
	Guard.prepare(session, blocking_b)
	deployments.clear()
	fired.clear()
	check("formal guard started", Guard.start(session, expanded, node_first))
	session.deployment.changed.connect(func(event):
		deployments.append(event.duplicate(true))
		journal.append({"deployment":event.duplicate(true)}))


func tick(move := Vector2.ZERO, pulse := false, dash := false, fire := false) -> void:
	if session.deployment != null:
		journal.append({"prior_deployment":session.deployment.snapshot()})
	await super.tick(move, pulse, dash, fire)
	for shot: Dictionary in world.shots.values():
		if shot.has("source_key") and not fired.has(shot.source_key):
			fired[shot.source_key] = {"type":"first_observed_shot","key":shot.source_key,"id":shot.id,
				"kind":shot.kind,"node":shot.node_damage_allowed,"target":shot.intended_target,
				"born":shot.born,"heading":shot.dir,"origin":shot.origin}
			journal.append(fired[shot.source_key].duplicate(true))


func by_type(type: String, key := "") -> Array:
	return deployments.filter(func(e): return e.type == type and (key.is_empty() or e.key == key))


func preparation() -> void:
	await fresh("R5", "prepare does not start the clock", Vector3(-2,0,6))
	Guard.prepare(session, true)
	money.energy = 15
	for i in 1870:
		await tick()
	check("thirty seconds in preparation consumes no guard time or supply", is_inf(m.deadline) and m.status == "active" and not m.supply_active and ledger.all(func(e): return e.kind != "supply"))
	check("no autonomous wave in preparation", session.deployment == null and world.targets.is_empty())
	var start: float = session.logic_seconds
	check("authored deployment starts successfully", Guard.start(session,true,false))
	check("all requests use this real battle start", near(m.deadline-start,30) and session.deployment.pending.size()==8 and near(session.deployment.pending["R5.B1"].due,start+10))
	await tick()
	check("resources first receive supply after activation", m.supply_active and ledger.any(func(e): return e.kind=="supply"))
	check("repeated start cannot reset guard", not Guard.start(session,true,false) and near(m.deadline,start+30))


func capacity_cases() -> void:
	for expanded in [false,true]:
		await begin("bounded partial wave, eight" if expanded else "bounded partial wave, five",Vector3(-2,0,6),expanded)
		# Directed capacity fixture. Shield the node from incoming orbs with a
		# real sweep obstacle and keep the stationary player in test immunity.
		world.immunity_intervals.append(Vector2(0,31))
		world.walls.append({"id":"probe/shield", "polygon":PackedVector2Array([
			Vector2(-9,0), Vector2(9,0), Vector2(9,0.5), Vector2(-9,0.5)])})
		var limit := 6 if expanded else 4
		var total := 8 if expanded else 5
		var last_warnings := []
		var peak := 0
		check("finite recipe rejects a ninth or sixth reservation", not session.deployment.request_wave(
			{"key":"probe/extra","kind":"N01","required":false},[Vector3(-8,0,-6)],0.0))
		for i in 1803:
			await tick()
			peak = maxi(peak, session.deployment.actors.size())
			if m.status != "active":
				break
		for id: String in world.targets:
			var body: Dictionary = world.targets[id]
			var remote := id in ["R5.A1","R5.A2","R5.B1","R5.C1","R5.C3"]
			check("actual HP and attack role "+id,body.hp==(3 if id=="R5.C1" else 1) and fired.has(id)==remote)
			if remote:
				var shot: Dictionary = fired[id]
				check("actual node-qualified Y "+id,shot.node and shot.kind=="y" and shot.target=="node")
		for e: Dictionary in by_type("activated"):
			var starts := by_type("warning", e.key)
			check("complete warning and safe active pose "+str(e.key),not starts.is_empty() and near(e.time-starts.back().time,Guard.WARNING) and starts.back().point==e.point)
			if e.key.begins_with("R5.C"):
				last_warnings.append(e.key)
		check("last slots prioritize node attacker",last_warnings==["R5.C1"])
		check("liveness and finite roster bounds",peak==limit and by_type("activated").size()==limit and by_type("cancelled").size()==total-limit)
		check("unavailable identities expire once",by_type("cancelled").all(func(e):return e.reason=="expired" and near(e.time,22.0+Guard.WAIT)))
		check("terminal retires optional survivors without inventing kills",m.status=="success" and near(m.terminal_at,30) and world.targets.size()==limit and event_total("target_death")==0 and by_type("retired").size()==limit and not m.supply_active and session.deployment.pending.is_empty() and world.shots.is_empty())


func event_total(kind: String) -> int:
	return events.filter(func(e): return e.type==kind).size()


func blockage() -> void:
	await begin("occupied second first-batch footprint", Vector3(-4,0,-6))
	for i in 212:
		await tick()
	check("independent A1 deploys; occupied A2 expires and cannot compensate",by_type("activated","R5.A1").size()==1 and by_type("waiting","R5.A2").size()==1 and by_type("cancelled","R5.A2").size()==1 and not world.targets.has("R5.A2"))
	await begin("occupied after warning starts",Vector3(-2,0,6))
	await tick()
	p.position=Vector3(0,0,-6)
	for i in ceili(Guard.WARNING*60)+2:
		await tick()
	check("unsafe birth withdrawn after complete warning", by_type("point_lost","R5.A1").size()==1 and not world.targets.has("R5.A1"))
	p.position=Vector3(-2,0,6)
	for i in ceili(Guard.WARNING*60)+20:
		await tick()
	var born := by_type("activated","R5.A1")
	var warnings := by_type("warning","R5.A1")
	check("full warning restarts after safety returns",born.size()==1 and warnings.size()==2 and near(born[0].time-warnings[1].time,Guard.WARNING))
	await begin("failure cancels warnings before activation",Vector3(-2,0,6))
	await tick()
	orb(p.position+Vector3.UP*0.58,session.logic_seconds,false,5)
	await tick()
	check("player death cancels all pending waves and all markers immediately",m.reason=="player_dead" and by_type("cancelled").size()==8 and by_type("cancelled").all(func(e):return e.reason=="mission_failure") and session.deployment._markers.is_empty() and by_type("activated").is_empty() and world.shots.is_empty())


func ownership() -> void:
	for node_first: bool in [false,true]:
		for mode: String in ["vulnerable","protected","dash","white","earlier_player","earlier_node"]:
			var start := Vector3(0,0,2.95)
			if mode == "earlier_player":
				start.z = 1.8
			elif mode == "earlier_node":
				start.z = 6.0
			await begin("one orb "+mode+" node_first="+str(node_first),start,true,node_first)
			# Start outside the independent physical cylinder (1.05 centre to centre).
			# At z=3.46 the orb overlaps both hurt circles at birth.
			var origin := Vector3(0,0.58,3.46)
			var stamp: float = session.logic_seconds
			if mode in ["earlier_player","earlier_node"]:
				origin.z = -1.0
			if mode == "protected":
				orb(start+Vector3.UP*0.58,stamp,false)
				await tick()
				stamp = session.logic_seconds
			var hp: int = world.hp
			var id := orb(origin,stamp,true,1,"y",Vector3.BACK,15)
			if mode == "white":
				world.spawn_paid_player(origin,Vector3.FORWARD,stamp,func(): return money.request("shot",stamp,"",world.settled_until(stamp)))
			await tick(Vector2.RIGHT if mode=="dash" else Vector2.ZERO,false,mode=="dash")
			for i in 22:
				await tick()
			var player_hit := mode=="earlier_player" or (mode=="vulnerable" and not node_first)
			var node_hit := not player_hit and mode!="white"
			check("measured HP and independent integrity",world.hp==hp-int(player_hit) and m.integrity==6-int(node_hit))
			check("single exit has expected chronological owner",events.filter(func(e):return e.type=="exit" and e.id==id and e.reason==("player_hit" if player_hit else ("node_hit" if node_hit else "cancel"))).size()==1)
			if mode=="dash":
				check("real dash paid",ledger.any(func(e):return e.kind=="dash" and e.accepted))
			if mode=="white":
				check("real white paid and simultaneous cancellation",ledger.any(func(e):return e.kind=="shot" and e.accepted) and event_total("cancel")==1)


func payment_order() -> void:
	await begin("shared payment order on first supplied tick",Vector3(-3,0,5))
	money.energy = 51
	await tick(Vector2.RIGHT,true,true,true)
	var requests := ledger.filter(func(e): return e.kind in ["dash","pulse","shot"])
	check("dash then pulse paid before unaffordable white",requests.map(func(e): return e.kind)==["dash","pulse","shot"] and requests.map(func(e): return e.accepted)==[true,true,false] and requests[2].reason=="insufficient")
	check("requests debit actual shared balance",requests.size()==3 and near(requests[0].balance,31) and near(requests[1].balance,1) and near(requests[2].balance,1))
	check("supply credits actual occupied time after the requests",m.supply_active and ledger.any(func(e): return e.kind=="supply" and e.actual>0 and e.sequence>requests[2].sequence))


func radius() -> void:
	for offset: float in [-0.001,0.001]:
		await begin("node hurt radius offset "+str(offset),Vector3(-4,0,7))
		var z := 4.0+0.75+0.4425+offset
		var id := orb(Vector3(-2,0.58,z),0,true,1,"y",Vector3.RIGHT,12)
		for i in 18:
			await tick()
		check("swept tangent uses node radius 0.75 independent of physical blocker 0.60",m.integrity==(5 if offset<0 else 6) and world.shots.has(id)==(offset>0))


func last_instant() -> void:
	for offset: float in [-0.001,0.0,0.001]:
		await fresh("R5","player fatal contact at deadline "+str(offset),Vector3(-2,0,6))
		var player_point: Vector3 = p.position + Vector3.UP*0.58
		var born := 29.75
		var dx := 0.7425+5.0*(30+offset-born)
		for i in 1803:
			if i==1785:
				orb(player_point+Vector3.LEFT*dx,born,false,5,"n",Vector3.RIGHT,5)
			await tick()
			if m.status!="active":
				break
		check("player fatal contact before/tied wins; after deadline retires",m.reason==("player_dead" if offset<=0 else "guard_completed") and near(m.terminal_at,30.0+minf(offset,0),0.0000003))
		check("node and account settle once",m.integrity==6 and event_total("mission_terminal")==1 and not m.supply_active)
	await fresh("R5","deadline during a legal outstanding telegraph",Vector3(-2,0,6))
	check("finite directed wave installed", session.deploy_enemies([],{}, {},0))
	session.deployment.changed.connect(func(ev):journal.append({"deployment":ev.duplicate(true)}))
	check("late warning accepted",session.deployment.request_wave({"key":"probe/late","kind":"N01","required":false},[Vector3(0,0,-5)],29.7,0.9,2.5))
	for i in 1803:
		await tick()
		if m.status!="active":
			break
	check("warned identity never activates past cutoff",near(m.terminal_at,30) and world.targets.is_empty() and session.deployment._markers.is_empty() and session.deployment.pending.is_empty())


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(out.path_join("trace.jsonl"),FileAccess.WRITE)
	session = Session.new()
	session.room_factory = Area.create
	session.capacity_content_enabled = false
	root.add_child(session)
	await preparation()
	await capacity_cases()
	await blockage()
	await ownership()
	await payment_order()
	await radius()
	await last_instant()
	await blocking()
	await supply()
	await guard_shots()
	close_case()
	session.free()
	trace.close()
	var file := FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify({"engine":Engine.get_version_info().string,"checks":checks,
		"failures":failures,"display_frames":frames,"steps":step_count},"\t",true,true))
	file.close()
	print("R5 guard checks=",checks.size()," failures=",failures.size()," steps=",step_count)
	quit(int(not failures.is_empty()))
