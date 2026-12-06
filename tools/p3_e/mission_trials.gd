extends SceneTree

const Session := preload("res://scripts/core/game_session.gd")
const RoomSpec := preload("res://scripts/world/room_spec.gd")
const STEP := 1.0 / 60.0
const GUARD := Vector3(0, 0.58, 4)
const BLACK := Vector3(8, 0.58, 0)
var session
var p
var m
var world
var grid
var money
var out := ""
var trace: FileAccess
var scenario: String
var checks: Array = []
var failures: Array = []
var journal: Array = []
var events: Array = []
var ledger: Array = []
var last_state := {}
var step_count := 0
var frames := 0
var cycles: Array = []

func _initialize() -> void:
	process_frame.connect(func(): frames += 1)
	run.call_deferred()

func check(title: String, ok: bool) -> void:
	checks.append([scenario,title,ok])
	if not ok:
		failures.append([scenario,title])
		print("FAILED ",scenario," / ",title)

func near(a: float,b: float,tolerance := 0.00001) -> bool:
	return absf(a-b) <= tolerance

func serial(v: Variant) -> Variant:
	if v is Vector3 or v is Vector3i:
		return [v.x,v.y,v.z]
	if v is Vector2 or v is Vector2i:
		return [v.x,v.y]
	if v is Transform3D:
		return [serial(v.origin),serial(v.basis.x),serial(v.basis.y),serial(v.basis.z)]
	if v is Array:
		return v.map(serial)
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = serial(v[k])
		return o
	return v

func observe(e: Dictionary) -> void:
	var row: Dictionary = e.duplicate(true)
	events.append(row)
	journal.append({"combat":row})

func observe_money(e: Dictionary) -> void:
	var row := e.duplicate(true)
	row.erase("session_id")
	ledger.append(row)
	journal.append({"resource":row})

func fresh(card: String, label: String, start: Vector3) -> void:
	scenario = label
	if session.active():
		session.stop()
	# Only initial placement is prescribed. Subsequent paths use CharacterBody3D.
	var spec := RoomSpec.new()
	spec.card = card
	events.clear()
	ledger.clear()
	last_state.clear()
	session.start(spec,42)
	session.set_physics_process(false)
	p = session.room.get_node("Cleaner")
	p.position = start
	p.set_replay_enabled(true)
	m = session.mission
	grid = session.grid
	world = session.combat
	money = session.resources
	world.resolved.connect(observe)
	money.recorded.connect(observe_money)
	await physics_frame

func tick(move := Vector2.ZERO, pulse := false, dash := false, fire := false) -> void:
	await physics_frame
	p.set_replay_input(move,session.room.camera.unproject_position(p.position+Vector3.RIGHT*4),true,fire,dash,pulse)
	session._physics_process(STEP)
	var all_shots := []
	for s: Dictionary in world.shots.values():
		all_shots.append([s.id,s.kind,s.pos,s.born,s.expires])
	var targets := {}
	for key in world.targets:
		targets[key] = world.targets[key].hp
	# Store a complete initial state and lossless deltas thereafter, including every cell.
	var state: Dictionary = grid.snapshot()
	var row := {"case":scenario,"generation":session.generation,"step":session.physics_step,
		"time":session.logic_seconds,"input":[move,pulse,dash,fire],"position":p.position,"velocity":p.velocity,
		"path":p.motion_path,"hp":world.hp,"energy":money.energy,"aim":p.aim_direction,
		"floor":grid.floor_at(session.card,p.position),"shots":all_shots,"targets":targets,
		"status":m.status,"terminal_at":m.terminal_at,"reason":m.reason,"progress":m.progress(),
		"integrity":m.integrity,"supply":m.supply_active,"events":journal}
	if state != last_state:
		row["world_state"] = state
		last_state = state.duplicate(true)
	trace.store_line(JSON.stringify(serial(row),"",true,true))
	journal.clear()
	step_count += 1

func target(id: String,point := BLACK) -> void:
	world.add_target(id,point,0.40,1)
	world.targets[id].policy = "black"
	m.enroll(id,world.targets)

func kill(id: String) -> void:
	# Controlled black target and contact at birth exercise real damage and exit.
	var at: float = session.logic_seconds
	var pay := func(): return money.request("shot",at,"",world.settled_until(at))
	world.spawn_paid_player(world.targets[id].point,Vector3.RIGHT,at,pay)

func orb(point: Vector3, at: float, node := false, damage := 1, kind := "n", direction := Vector3.RIGHT, speed := 5.0) -> int:
	return world.spawn_shot(kind,point,direction,at,speed,damage,4.8,true,node)

func walk_to(point: Vector2) -> void:
	for i in 360:
		var offset := point-Vector2(p.position.x,p.position.z)
		if offset.length() < 0.34:
			return
		await tick(offset.normalized())
	check("waypoint reached "+str(point),false)

func paid_pulse() -> void:
	while session.logic_seconds + 0.000000001 < money.pulse_ready or money.energy < 30:
		await tick()
	await tick(Vector2.ZERO,true)
	await tick()

func d04() -> void:
	for variant: String in ["A","B"]:
		for case_id in 11:
			var pos := Vector3(-9,0,-5)
			if case_id == 1: pos = Vector3(-10.8,0,-8.4)
			if case_id == 2: pos = Vector3(-3.5,0,-5)
			if case_id == 3: pos = Vector3(1,0,-5)
			for reverse: bool in [false,true]:
				await fresh("R3","D04_%s_%02d_rev_%s" % [variant,case_id+1,reverse],pos)
				if reverse:
					session.room.move_child(world,0)
					session.room.move_child(p,session.room.get_child_count()-1)
				m.d04 = variant
				var stamp := STEP if case_id != 10 else 2*STEP
				m.next_spread = stamp + (0.001 if case_id in [4,8] else (-0.001 if case_id==5 else 0.0))
				if case_id in [6,7,8]:
					# Declared precondition: both static regions already cleared in this world.
					grid.pulse("R3",Vector3(6,0,3))
					grid.pulse("R3",Vector3(-6,0,3))
				var ids := ["lead","tail"]
				if reverse: ids.reverse()
				for id: String in ids:
					target(id, BLACK if id=="lead" else Vector3(-2,0.58,4))
				m.seal_roster()
				if case_id in [6,7,8]:
					kill("lead")
				await tick()
				if case_id==10: await tick()
				var deadly: bool = case_id==7
				if deadly and reverse:
					orb(p.position+Vector3.UP*0.58,stamp,false,5)
				if case_id in [6,7,8]: kill("tail")
				if deadly and not reverse:
					orb(p.position+Vector3.UP*0.58,stamp,false,5)
				await tick(Vector2.ZERO,true)
				await tick()
				var spreads_last: bool = case_id==4 or (variant=="B" and case_id not in [5,8])
				check("paid once",ledger.filter(func(e):return e.kind=="pulse" and e.accepted).size()==1)
				if case_id in [2,3]:
					check("source disabled, all dynamic anchors clean",not grid.infected("R3.S") and not grid.infected("R3.A") and not grid.infected("R3.B") and not grid.infected("R3.C"))
				elif case_id==1:
					check("peripheral only; unchanged infected anchor, A count reflects order",grid.infected("R3.A") and ((grid.remaining("R3.A").size()==21)==spreads_last))
				else:
					check("anchor follows absolute time and candidate",grid.infected("R3.A")==spreads_last and grid.infected("R3.C")==spreads_last)
				if case_id in [6,7,8]:
					var expect := "failure" if deadly else ("success" if not spreads_last else "active")
					check("terminal from committed state",m.status==expect)
					check("equal-weight threshold value",near(m.progress(),40 if spreads_last else 80))
				else:
					check("remaining necessary enemy keeps mission active",m.status=="active")

func room_routes() -> void:
	for reverse: bool in [false,true]:
		await fresh("R1","R1_order_"+str(reverse),Vector3(-5,0,-4))
		target("actor")
		m.seal_roster()
		if reverse: kill("actor")
		await paid_pulse()
		check("C directly cleared; A/B retain their anchors",not grid.infected("R1.C") and grid.infected("R1.A") and grid.infected("R1.B") and m.status=="active")
		await walk_to(Vector2(-4,1))
		await paid_pulse()
		await walk_to(Vector2(5,-3))
		await paid_pulse()
		if not reverse:
			check("files alone insufficient",m.status=="active")
			kill("actor")
			await tick()
		check("both required conditions open gate",m.status=="success" and m.gate_open())
	for i in 3:
		var pos := Vector3.ZERO if i==0 else (Vector3(-9,0,0) if i==1 else Vector3(0,0,0.5))
		await fresh("R2","R2_optional_"+str(i),pos)
		target("actor")
		m.seal_roster()
		if i: await paid_pulse()
		var before: int = grid.remaining("R2.A").size()
		kill("actor")
		await tick()
		check("zero, partial and full optional states all open gate",m.status=="success")
		check("optional template count",before==29 if i==0 else (before>0 and before<29 if i==1 else before==0))
		if i==0:
			await paid_pulse()
			check("safe post-success pulse still clears optional floor",not grid.infected("R2.A") and m.status=="success")
	for source_first: bool in [false,true]:
		var start := Vector3(0,0,-5) if source_first else Vector3(6,0,3)
		await fresh("R3","R3_route_source_"+str(source_first),start)
		target("actor")
		m.seal_roster()
		kill("actor")
		await paid_pulse()
		if source_first:
			check("source alone is three complete regions",near(m.progress(),60))
			await walk_to(Vector2(6,3))
		else:
			await walk_to(Vector2(-6,3))
			await paid_pulse()
			await walk_to(Vector2(-7,-5))
		await paid_pulse()
		check("current four regions win",near(m.progress(),80) and m.status=="success")
	for card: String in ["R4","R6"]:
		await fresh(card,card+"_actual_child",Vector3.ZERO)
		target("parent")
		m.seal_roster()
		target("actual_child",Vector3(-6,0.58,1))
		check("unspawned request rejected",not m.enroll("cancelled",world.targets))
		kill("parent")
		await tick()
		check("surviving generated child holds mission",m.status=="active")
		kill("actual_child")
		await tick()
		check("no cancelled-request debt",m.status=="success")


func ground() -> void:
	for point: Vector3 in [Vector3(-7.5,0,0.5),Vector3(-7.5002,0,0.5),Vector3(-4,0,0)]:
		await fresh("R2","damage_square_"+str(point),point)
		await tick()
		var inside := point.x>=-7.5
		check("closed square includes its corner",world.hp==(4 if inside else 5))
		if inside:
			for i in 61: await tick()
			check("protection ends at one second in live hazard",world.hp==3)
			await paid_pulse()
			var saved_hp: int = world.hp
			for i in 65: await tick()
			check("standing pulse stops further tile damage",world.hp==saved_hp and grid.floor_at("R2",p.position)==0)
	await fresh("R2","danger_priority",Vector3(-4,0,0))
	orb(p.position+Vector3.UP*.58,0,false,2)
	world.add_target("body",p.position,0.5,3,3)
	await tick()
	var rows := events.filter(func(e):return e.type=="damage")
	check("tile, orb and body resolve once at max 3",rows.size()==1 and rows[0].amount==3 and rows[0].sources.size()>=3 and world.hp==2)
	await fresh("R2","dash_cross_into_hazard",Vector3(-8,0,0))
	for i in 10: await tick(Vector2.RIGHT,false,i==0)
	check("swept dash enters dangerous floor while immune",bool(grid.floor_at("R2",p.position)&1) and world.hp==5)
	await tick()
	await tick()
	rows = events.filter(func(e):return e.type=="damage")
	check("stationary/normal tail resumes danger at exact end",rows.size()==1 and near(rows[0].time,0.18))
	await fresh("R2","kill_on_hazard",Vector3(-4,0,0))
	target("actor")
	m.seal_roster()
	await tick()
	kill("actor")
	await tick()
	var after: int = world.hp
	for i in 65: await tick()
	check("mission disables still-infected damage",world.hp==after and m.status=="success" and grid.infected("R2.A") and grid.floor_at("R2",p.position)==0)
	for in_inertia: bool in [false,true]:
		await fresh("R2","inertia_"+str(in_inertia),Vector3(4 if in_inertia else 0,0,1))
		await tick(Vector2.RIGHT)
		check("reference 48 acceleration and .45 floor multiplier",near(p.velocity.x,48*STEP*(0.45 if in_inertia else 1)))
		await tick(Vector2.LEFT)
		check("reversal continuous",absf(p.velocity.x)<0.01)
		await tick(Vector2.RIGHT)
		await tick()
		check("deceleration stops without overshoot",absf(p.velocity.x)<0.01)
		for i in 22: await tick(Vector2.RIGHT)
		check("normal maximum stays at 7.5",near(p.velocity.length(),7.5))
		if in_inertia:
			var old: float = p.velocity.length()
			await tick(Vector2.RIGHT,true)
			check("pulse while moving preserves speed and clears tile",near(old,p.velocity.length()) and grid.floor_at("R2",p.position)==0)
			await tick(Vector2.LEFT)
			check("normal acceleration restored on reverse",near(p.velocity.x,7.5-48*STEP))
	await fresh("R2","dash_into_inertia",Vector3(0.8,0,1))
	for i in 11: await tick(Vector2.RIGHT,false,i==0)
	check("dash distance preserved; inertia samples tail after dash",bool(grid.floor_at("R2",p.position)&2) and near(p.velocity.x,48*0.45*(11*STEP-0.18),0.0002))
	for i in 38: await tick(Vector2.RIGHT)
	check("normal motion exits inertia without clamping to zero",grid.floor_at("R2",p.position)==0 and near(p.velocity.x,7.5))

func guard_shots() -> void:
	for offset: float in [-0.001,0.0,0.001]:
		for reverse: bool in [false,true]:
			await fresh("R5","deadline_%f_reverse_%s" % [offset,reverse],Vector3(-2,0,6))
			for i in 5:
				var eta := 0.125 + (4-i if reverse else i)*0.05
				orb(GUARD+Vector3.LEFT*(1.1925 + 5*eta),0,true)
			for i in 1802:
				if i==1785:
					# At 29.75 this already-live projectile is in flight before the deadline.
					# A 0.75 target + 0.4425 black orb touch at center distance 1.1925.
					var now: float = session.logic_seconds
					var travel := 30.0+offset-now
					orb(GUARD+Vector3.LEFT*(1.1925+5*travel),now,true)
				await tick()
				if m.status!="active": break
			var dead := offset<=0
			check("separate node failure with living player or protected first success",m.status==("failure" if dead else "success") and world.hp==5 and m.integrity==(0 if dead else 1))
			check("absolute terminal time",near(m.terminal_at,30.0+minf(offset,0),0.0000003))
			check("node supply stops at locked terminal",not m.supply_active)
			check("no later spawn can defeat locked task",orb(GUARD,session.logic_seconds,true)==0)
	for kind: String in ["eligible","unauthorized","player_first","node_first","pulse","intercept","paid_white"]:
		var pos := Vector3(0,0,0) if kind=="player_first" else Vector3(0,0,6.8)
		await fresh("R5","guardian_contact_"+kind,pos)
		var id := 0
		if kind=="eligible" or kind=="unauthorized":
			id = orb(GUARD,0,kind=="eligible",3)
		elif kind=="player_first" or kind=="node_first":
			id = orb(Vector3(0,0.58,-2),0,true,1,"n",Vector3.BACK,18)
		elif kind=="pulse":
			id = orb(GUARD,0,true,1,"y")
			await tick(Vector2.ZERO,true)
		elif kind=="intercept":
			id = orb(Vector3(0,0.58,1),0,true,1,"y",Vector3.BACK,4)
			world.spawn_paid_player(Vector3(0,0.58,2),Vector3.FORWARD,0,func():return money.request("shot",0))
		else:
			world.spawn_paid_player(Vector3(0,0.58,1.5),Vector3.BACK,0,func():return money.request("shot",0))
		for i in 48: await tick()
		var exits := events.filter(func(e):return e.type=="exit" and e.id==id)
		check("only independently eligible unobstructed orb hurts node",m.integrity==(5 if kind in ["eligible","node_first"] else 6))
		check("guard projectile may hit intervening player",world.hp==(4 if kind=="player_first" else 5))
		if kind in ["eligible","node_first","player_first","pulse","intercept"]:
			check("same shot retires exactly once",exits.size()==1)
	await fresh("R5","pulse_cannot_repair_guard",Vector3(0,0,6))
	orb(GUARD,0,true)
	await tick()
	await paid_pulse()
	check("pulse leaves damaged integrity intact",m.integrity==5)
	for node_first: bool in [false,true]:
		await fresh("R5","body_node_tie_"+str(node_first),Vector3(0,0,4))
		m.node_first = node_first
		orb(GUARD,0,true)
		await tick()
		check("single owner consumes tie candidate",world.hp==(5 if node_first else 4) and m.integrity==(5 if node_first else 6))

# Independent slab integration uses only measured motion endpoints. Stationary
# boundary segments contribute their full duration; isolated points have zero time.
func supply_fraction(a: Vector3,b: Vector3) -> float:
	var lo := 0.0
	var hi := 1.0
	for pair in [[a.x,b.x,-6.0,6.0],[a.z,b.z,1.0,7.0]]:
		var delta: float = pair[1]-pair[0]
		if is_zero_approx(delta):
			if pair[0]<pair[2] or pair[0]>pair[3]: return 0
		else:
			var c: float = (pair[2]-pair[0])/delta
			var d: float = (pair[3]-pair[0])/delta
			lo = maxf(lo,minf(c,d))
			hi = minf(hi,maxf(c,d))
	return maxf(0,hi-lo)

func supply() -> void:
	for point: Vector3 in [Vector3(0,0,2),Vector3(-6,0,1),Vector3(6,0,7),Vector3(6.001,0,7),Vector3(0,0,.99)]:
		await fresh("R5","supply_square_"+str(point),point)
		await tick()
		var within := point.x<=6 and point.z>=1
		var rows := ledger.filter(func(e):return e.kind=="supply")
		check("stationary boundary and full overflow",within==m.supply_active and (not within or (not rows.is_empty() and near(rows[0].overflow,65*STEP))))
	await fresh("R5","supply_rect_integral",Vector3(-7.1,0,1.1))
	money.energy = 50
	var expected := 0.0
	for i in 90:
		await tick(Vector2.RIGHT if i<35 else Vector2.LEFT,false,i in [0,64],i==12)
		for seg: Dictionary in p.motion_path:
			expected += 65*STEP*(seg.t1-seg.t0)*supply_fraction(seg.from,seg.to)
	var nominal := 0.0
	var actual := 0.0
	for e: Dictionary in ledger:
		if e.kind=="supply":
			nominal+=e.nominal
			actual+=e.actual
	check("normal and dash crossing integrate measured occupancy",expected>20 and near(nominal,expected,0.00003))
	check("finite payments and clamped credit",actual<=nominal+0.00001 and ledger.any(func(e):return e.kind=="shot" and e.accepted))
	var old = money
	var old_value: float = old.energy
	session.stop()
	old.advance_to(100)
	check("room exit retires supply and resource generation",not old.active and near(old.energy,old_value))

func blocking() -> void:
	for block: bool in [false,true]:
		for action: String in ["walk","dash","detour"]:
			await fresh("R5","D05_"+str(block)+"_"+action,Vector3(0,0,6.2))
			session.infection_view.set_guard_blocking(block)
			var minimum := 100.0
			var hits := []
			var distances := []
			# Same real projectile and initial path for A/B in each pair.
			await physics_frame
			for j in 78:
				if j==30:
					orb(Vector3(0,0.58,0),session.logic_seconds,true,1,"n",Vector3.BACK,5)
				var dir := Vector2.UP
				if action=="detour":
					if j<18: dir=Vector2.RIGHT
					elif j>53: dir=Vector2.LEFT
				await tick(dir,false,action=="dash" and j==0)
				var dist: float = p.position.distance_to(Vector3(0,0,4))
				minimum = minf(minimum,dist)
				for collision: KinematicCollision3D in p.contacts:
					var id := str(collision.get_collider().name)
					if not id in hits: hits.append(id)
				if j in [0,10,29,53,77]:
					distances.append([j,serial(p.position),dist])
			trace.store_line(JSON.stringify({"d05_case":scenario,"endpoint":serial(p.position),"closest":minimum,"contacts":hits,"samples":distances,"hp":world.hp,"integrity":m.integrity}))
			if action=="detour":
				check("side route reaches far side",p.position.z<3.0)
			else:
				check("real path crosses A or stops at independent B collider",p.position.z>4.8 if block else p.position.z<3)
				check("closest center follows independent physical radius",minimum>0.95 if block else minimum<0.25)
			check("one ballistic recipient despite candidate change",m.integrity+world.hp==10)

func recovery() -> void:
	session.stop()
	await process_frame
	var counts: Array = []
	for i in 12:
		await fresh("R5","release_"+str(i+1),Vector3(0,0,5))
		var ref: WeakRef = weakref(p)
		var view: WeakRef = weakref(session.infection_view)
		var old = money
		orb(GUARD,0,true)
		await tick(Vector2.RIGHT,true,true,true)
		session.stop()
		await process_frame
		var row := {"cycle":i+1,"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"orphans":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			"bytes":OS.get_static_memory_usage(),"retired":not old.active and ref.get_ref()==null and view.get_ref()==null}
		counts.append([row.nodes,row.orphans,row.resources])
		cycles.append(row)
		check("player/view freed and energy retired",row.retired)
	check("finite live nodes/resources stable",counts.all(func(row):return row==counts[0]) and counts[0][1]==0)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(out.path_join("trace.jsonl"),FileAccess.WRITE)
	session = Session.new()
	root.add_child(session)
	session.lifecycle.connect(func(kind,id,gen,seq,step,t):journal.append({"lifecycle":[kind,gen,seq,step,t]}))
	await d04()
	await room_routes()
	await early_unlock()
	await ground()
	await guard_shots()
	await supply()
	await blocking()
	await recovery()
	session.free()
	trace.store_line(JSON.stringify(serial({"final_lifecycle":journal}),"",true,true))
	trace.close()
	var result := FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	result.store_line(JSON.stringify({"checks":checks,"failures":failures,"steps":step_count,
		"display_frames":frames,"release":cycles},"\t",true,true))
	result.close()
	print("P3E_TRIALS checks=",checks.size()," steps=",step_count," failures=",failures.size())
	quit(int(not failures.is_empty()))



func early_unlock() -> void:
	await fresh("R1","peripheral_file_and_cross_wall",Vector3(-8.9,0,1))
	target("actor")
	m.seal_roster()
	kill("actor")
	await paid_pulse()
	check("single peripheral file tile leaves required anchor incomplete",m.status=="active" and grid.function_state("R1.A")=="partial")
	await walk_to(Vector2(-3,-7.8))
	await paid_pulse()
	check("actual player behind closed wall cleans connector H center and leaves life intact",
		grid.function_state("H-01")=="conditional" and world.hp==5)
	await walk_to(Vector2(5,-3))
	await paid_pulse()
	check("B clears C while A and H eligibility remain independent",grid.is_clean("R1","C") and grid.is_clean("R1","B") and grid.infected("R1.A") and grid.function_state("H-01")=="conditional")
	await walk_to(Vector2(-4,1))
	await paid_pulse()
	check("upstream success now unlocks already-clean H without claim",m.gate_open() and grid.function_state("H-01")=="ready" and world.hp==5)
	var snap: Dictionary = grid.snapshot()
	session.stop()
	var imported = load("res://scripts/world/infection_world.gd").new()
	check("rebuild logical world in memory",imported.restore(snap))
	var spec := RoomSpec.new()
	spec.card = "R2"
	session.start(spec,43,imported)
	session.set_physics_process(false)
	check("next room uses carried cross-wall H-01",session.grid.function_state("H-01")=="ready" and session.grid.room_terminal("R1")=="success")
	session.stop()
	spec.card = "R1"
	session.start(spec,44,imported)
	session.set_physics_process(false)
	check("return to R1 keeps successful files in new room view",session.mission.gate_open() and session.grid.is_clean("R1","A") and session.infection_view.functions["R1.A"]!=null)
