extends SceneTree

const MAIN := preload("res://main.tscn")
const Money := preload("res://scripts/combat/shared_energy.gd")
const T := preload("res://scripts/combat/tuning.gd")
const STEP := 1.0/60.0
var main: Node
var session
var player
var trace: FileAccess
var out: String
var label := ""
var step_count := 0
var display_frames := 0
var checks: Array = []
var ledger: Array = []
var events: Array = []
var buffer: Array = []
var failures: Array = []
var oracle: Array = []


func _initialize() -> void:
	process_frame.connect(func(): display_frames += 1)
	run.call_deferred()


func ck(name_: String, ok: bool) -> void:
	checks.append({"case":label,"check":name_,"passed":ok})
	if not ok:
		failures.append(label + ": " + name_)


func near(a: float, b: float, tol := 1e-7) -> bool:
	return absf(a-b) <= tol


func serial(value: Variant) -> Variant:
	if value is Vector3:
		return [value.x,value.y,value.z]
	if value is Vector2:
		return [value.x,value.y]
	if value is Array:
		return value.map(serial)
	if value is Dictionary:
		var copy := {}
		for k in value:
			copy[k] = serial(value[k])
		return copy
	return value


func money(row: Dictionary) -> void:
	var item := row.duplicate()
	assert(item.session_id == session.get_instance_id() and item.generation == session.generation)
	item.erase("session_id") # Each Godot process has its own object identity.
	ledger.append(item)
	buffer.append({"resource":item})


func see(event: Dictionary) -> void:
	events.append(event.duplicate(true))
	buffer.append({"combat":event.duplicate(true)})


func reset_case(name_: String, balance: float = 100) -> void:
	session.reset_for_test()
	session.set_physics_process(false)
	player = session.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	label = name_
	events.clear()
	ledger.clear()
	buffer.clear()
	session.resources.energy = balance # Explicit initial condition of this fixture.
	session.resources.recorded.connect(money)
	session.combat.resolved.connect(see)


func tick(move := Vector2.ZERO, fire := false, dash := false, pulse := false, inside := true) -> void:
	await physics_frame
	var pixel: Vector2 = session.room.camera.unproject_position(Vector3(5,0,2))
	player.set_replay_input(move, pixel, inside, fire, dash, pulse)
	session._physics_process(STEP)
	var w = session.combat
	var r = session.resources
	var shots := []
	for s: Dictionary in w.shots.values():
		shots.append([s.id,s.kind,s.born,s.expires,s.pos,s.dir,s.get("graze_state","")])
	var snapshot := {"case":label, "generation":session.generation,"step":session.physics_step,
		"t":session.logic_seconds,"pos":player.global_position,"velocity":player.motion_velocity,
		"path":player.motion_path,"aim":player.aim_direction,"pointer_valid":player.pointer_valid,
		"held":player.primary_held,"hp":w.hp,"protected_until":maxf(-1,w.protected_until),
		"failed_at":w.failed_at,"dash_until":maxf(-1,player.dash_until),"dash_direction":player.dash_direction,
		"input":[move,fire,dash,pulse,inside],"energy":r.energy,"recovery":r.fast_after,
		"pulse_ready":r.pulse_ready,"attack":r.attacking,"shots":shots,"events":buffer}
	trace.store_line(JSON.stringify(serial(snapshot),"",true,true))
	buffer.clear()
	step_count += 1


func actions() -> Array:
	return ledger.filter(func(row): return row.kind in ["shot","dash","pulse"])


func births() -> Array:
	return events.filter(func(e): return e.type == "shot" and e.kind == "player")


func resource_oracle() -> void:
	label = "independent energy timeline"
	var r := Money.new(17,2)
	r.recorded.connect(func(e):oracle.append(e))
	r.energy = 0
	r.set_attack(0,true)
	ck("insufficient single shot",not r.request("shot",0) and r.energy == 0)
	r.advance_to(0.5)
	ck("held empty half second pays 0.5 x 8",near(r.energy,4))
	ck("only a new request spends the income",r.request("shot",0.5) and near(r.energy,0))
	r.set_attack(1.0,false)
	r.set_supply(&"A",3,1)
	r.set_supply(&"B",9,1)
	r.advance_to(1.8)
	ck("release restarts 0.8s delay; overlapping supply contributes 9",near(r.energy,4+0.8*(8+9)))
	r.set_supply(&"B",0,1.8)
	r.credit_graze(1.9,19)
	r.advance_to(2.0)
	ck("fast rate 22 plus remaining supply 3; graze preserves delay",near(r.energy,27.6) and near(r.fast_after,1.8))
	r.energy = 98
	r.credit_graze(2,20)
	var line: Dictionary = oracle.back()
	ck("partial reward stores 2 and discards 3",r.energy==100 and line.actual==2 and line.overflow==3)
	r.credit_graze(2,21)
	ck("full reward overflow consumed",oracle.back().actual == 0 and oracle.back().overflow==5)
	ck("empty pulse pays once",r.request("pulse",2) and near(r.fast_after,2.8))
	ck("early cooldown rejection leaves delay untouched",not r.request("pulse",2.1) and near(r.fast_after,2.8))
	ck("new pulse is eligible at exactly the cooldown deadline",r.request("pulse",4.5))
	r.close(4.5)
	var old := r.energy
	r.credit_graze(8,22)
	ck("retired generation refuses later income and spending",not r.request("dash",8) and old==r.energy)


func contest(balance: float, expected: Array, reverse: bool) -> void:
	reset_case("competition %.0f reverse=%s" % [balance,reverse], balance)
	var pixel: Vector2 = session.room.camera.unproject_position(Vector3(5,0,2))
	# Register two sets of physical button edges in opposite orders at t=0.
	player.set_replay_input(Vector2.RIGHT,pixel,true,reverse,not reverse,reverse)
	await tick(Vector2.RIGHT,true,true,true)
	var rows := actions()
	var actual: Array = rows.map(func(row):return row.accepted)
	ck("requests sorted dash, pulse, shot",rows.map(func(row):return row.kind) == ["dash","pulse","shot"])
	ck("permissions",actual==expected)
	var costs := (20 if expected[0] else 0)+(30 if expected[1] else 0)+(4 if expected[2] else 0)
	ck("net debit and unique white birth",near(session.resources.energy,balance-costs+8*STEP)
			and births().size()==int(expected[2]))


func attack_cycle() -> void:
	reset_case("zero graze held fire",0)
	for i in 150:
		await tick(Vector2.ZERO,true)
	var genuine := births()
	ck("0.5, 1.0, 1.5, 2.0 seconds pay four shots",genuine.size()==4)
	for i in genuine.size():
		ck("shot %d actual physical time" % i,near(genuine[i].time,(i+1)*0.5))
	ck("each approved shot creates exactly one ID",actions().filter(func(r):return r.accepted).size()==genuine.size())
	ck("held at zero uses combat recovery",session.resources.attacking and near(session.resources.energy,4))
	for i in 48:
		await tick()
	ck("release at 2.5; delay endpoints",not session.resources.attacking and near(session.resources.energy,10.4))
	for i in 60:
		await tick()
	ck("next second restores 22 without any graze",near(session.resources.energy,32.4) and births().size()==4)
	await tick(Vector2.RIGHT,false,true)
	ck("zero graze resources can fund normal dodge",actions().back().kind=="dash" and actions().back().accepted)
	reset_case("release before funds arrive",3.95)
	await tick(Vector2.ZERO,true)
	await tick()
	ck("later income cannot replay failed single shot",births().is_empty() and session.resources.energy>4)
	reset_case("black bar and return",60)
	await tick(Vector2.ZERO,true)
	await tick(Vector2.ZERO,true,false,false,false)
	ck("black bar cancels attack and starts recovery delay",not session.resources.attacking and near(session.resources.fast_after,STEP+0.8))
	for i in 14:
		await tick(Vector2.ZERO,true)
	ck("reentry without a new press cannot recharge in attack mode or fire",births().size()==1 and not session.resources.attacking)


func charge_edges() -> void:
	reset_case("dash pulse while held")
	await tick(Vector2.RIGHT,true,true,true)
	for i in 18:
		await tick(Vector2.LEFT,true,true,true)
	var dash_count := actions().filter(func(r):return r.kind=="dash").size()
	var pulse_count := actions().filter(func(r):return r.kind=="pulse").size()
	ck("holding both edges generates one of each; shooting continues",dash_count==1 and pulse_count==1 and births().size()==2)
	await tick()
	await tick(Vector2.RIGHT,false,true,true)
	var rows := actions()
	ck("fresh dodge after finish; pulse rejected independently",rows[-2].kind=="dash" and rows[-2].accepted
			and rows[-1].kind=="pulse" and rows[-1].reason=="cooldown")
	reset_case("pulse inside active dodge and shot")
	await tick(Vector2.RIGHT,false,true)
	var center: Vector3 = player.global_position
	await tick(Vector2.RIGHT,true,false,true)
	var pulses := events.filter(func(e):return e.type=="pulse")
	ck("release and muzzle use actual moved center",pulses.size()==1
			and pulses[0].center.distance_to(center)<1e-6 and births().size()==1)
	ck("empty pulse starts independent cooldown",near(session.resources.pulse_ready,STEP+2.5))


func danger(t: float, kind := "n") -> int:
	# The moving orb reaches the stationary hurt disc at exactly t.
	var p: Vector3 = player.global_position + Vector3(0.7425+5*t,0.58,0)
	return session.combat.spawn_shot(kind,p,Vector3.LEFT,0,5,5)


func boundaries() -> void:
	reset_case("earlier fatal before attempts")
	danger(STEP - 1e-5)
	await tick()
	var died_at: float = session.logic_seconds
	ck("fatal cuts accrual at contact",session.combat.failed and near(died_at,STEP-1e-5,1e-6)
			and near(session.resources.clock,died_at))
	await tick(Vector2.RIGHT,true,true,true)
	ck("dead generation cannot consume, emit or recover",actions().is_empty() and births().is_empty()
			and session.logic_seconds==died_at and not session.resources.active)
	for kind: String in ["pulse","dash","short"]:
		reset_case("pending lethal boundary "+kind,3 if kind=="short" else 100)
		danger(STEP,"n" if kind=="dash" else "y")
		await tick()
		ck("previous right-end group stays undecided",not session.combat.failed)
		await tick(Vector2.ZERO,false,kind=="dash",kind!="dash")
		ck("new pulse/dash protects only with permission",session.combat.failed==(kind=="short"))
		ck("boundary request has exact stamp",actions().size()==1 and near(actions()[0].time,STEP)
				and actions()[0].accepted==(kind!="short"))
	reset_case("protection expires at active dodge")
	session.combat.protected_until = STEP
	session.combat.add_target("body",player.global_position,1,2,2)
	await tick()
	await tick(Vector2.RIGHT,false,true)
	ck("new dash covers prior protection endpoint without extending it",session.combat.hp==5
			and near(session.combat.protected_until,STEP) and near(player.dash_until,STEP+0.18))
	reset_case("graze on seam cannot buy earlier pulse",29.80)
	var p: Vector3 = player.global_position
	# Relative outward motion ends the eligible pass at STEP. The start
	# balance + 8/60 remains below 30 until that pending reward is settled.
	var edge_x := sqrt(pow(T.GRAZE_RADIUS+T.ENEMY_RADIUS,2)-1.0)
	session.combat.spawn_shot("n",p+Vector3(edge_x-5*STEP,0.58,1),Vector3.RIGHT,0)
	await tick()
	await tick(Vector2.ZERO,false,false,true)
	var denied := actions()
	var rewards := ledger.filter(func(r):return r.kind=="graze")
	ck("held boundary reward follows the earlier failed request",denied.size()==1 and not denied[0].accepted
			and rewards.size()==1 and rewards[0].sequence>denied[0].sequence and session.resources.energy>30)
	await tick()
	await tick(Vector2.ZERO,false,false,true)
	ck("a new pulse edge spends credited reward",actions().back().accepted)
	var old = session.resources
	var previous: WeakRef = weakref(player)
	reset_case("generation cleanup")
	var balance: float = old.energy
	old.credit_graze(20,1)
	ck("discarded player is freed; old owner cannot change",previous.get_ref()==null and not old.active
			and near(old.energy,balance) and session.resources.energy==100 and not session.resources.attacking)


func mixed_encounter() -> void:
	reset_case("mixed moving encounter",60)
	for i in 180:
		var p: Vector3 = player.global_position
		var now: float = session.logic_seconds
		if i in [0,60,140]:
			# Cross the moving player's actual path in one physical step.
			for n in 9:
				session.combat.spawn_shot("y" if n%2==0 else "n",p+Vector3(-3,0.58,1+n*0.02),
						Vector3.RIGHT,now,360)
		if i in [25,100]:
			for n in 6:
				session.combat.spawn_shot("y" if n<4 else "n",p+Vector3(-3+n,0.58,-2),
						Vector3.FORWARD,now,5)
		if i==75:
			session.combat.spawn_shot("n",p+Vector3.UP*0.58,Vector3.RIGHT,now,5)
		var move := Vector2.RIGHT if i<70 else (Vector2(1,-1) if i<120 else Vector2.LEFT)
		await tick(move,i%45<30,i==12 or i==90,i==25 or i==100)
	var pulse := events.filter(func(e):return e.type=="pulse")
	var rewards := ledger.filter(func(e):return e.kind=="graze")
	ck("mixed run includes paid shots, independent dash and real cleared IDs",births().size()>5
			and actions().any(func(r):return r.kind=="dash" and r.accepted)
			and pulse.size()>0 and pulse[0].cleared_ids.size()>0)
	ck("mixed run includes actual damage, grazing, overflow and partial movement paths",session.combat.hp<5
			and rewards.size()>=9 and ledger.any(func(r):return r.overflow>0) and not session.combat.failed)


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(out.path_join("trace.jsonl"),FileAccess.WRITE)
	resource_oracle()
	main = MAIN.instantiate()
	root.add_child(main)
	session = main.session
	for reverse: bool in [false,true]:
		await contest(54,[true,true,true],reverse)
		await contest(30,[true,false,true],reverse)
		await contest(4,[false,false,true],reverse)
		await contest(3,[false,false,false],reverse)
	await attack_cycle()
	await charge_edges()
	await boundaries()
	await mixed_encounter()
	trace.close()
	main.free()
	var result := FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	result.store_line(JSON.stringify({"checks":checks,"failures":failures,"steps":step_count,
		"display_frames":display_frames,"oracle_ledger":oracle},"  ",true,true))
	result.close()
	print("P3D_SESSION assertions=",checks.size()," steps=",step_count," failures=",failures)
	quit(0 if failures.is_empty() else 1)
