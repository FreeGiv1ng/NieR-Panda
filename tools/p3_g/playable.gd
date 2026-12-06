extends SceneTree

const Lab := preload("res://tools/p3_g/lab.tscn")
var lab: Node
var out: String
var checks := []
var errors := []
var rows := []
var ledger := {}
var counts := {}
var min_hp := 5
var max_floor := 0

func _initialize() -> void:
	run.call_deferred()

func check(label: String, ok: bool) -> void:
	checks.append([label,ok])
	if not ok:
		errors.append(label)

func hero() -> Node:
	return lab.session.room.get_node("Cleaner")

func bind_room() -> void:
	hero().set_replay_enabled(true)
	ledger.clear()
	counts.clear()
	lab.session.resources.recorded.connect(func(entry: Dictionary):
		if entry.accepted:
			counts[entry.kind] = counts.get(entry.kind,0)+1
			ledger[entry.kind] = ledger.get(entry.kind,0.0) + (entry.actual if entry.kind in ["supply","graze"] else 1)
	)
	min_hp = lab.session.combat.hp
	max_floor = 0

func snapshot(name: String) -> void:
	var s = lab.session
	rows.append({"name":name,"mode":lab.mode,"card":s.card,"clock":s.logic_seconds,"generation":s.generation,
		"hp":s.combat.hp,"energy":s.resources.energy,"status":s.mission.status,"position":hero().position,
		"floor":s.grid.floor_at(str(s.card),hero().position),"min_hp":min_hp,"max_floor":max_floor,
		"targets":s.combat.targets.size(),"live":s.combat.shots.size(),"receipt":ledger.duplicate(),"count":counts.duplicate()})

func tick(move := Vector2.ZERO, shoot := false, pulse := false) -> void:
	var p := hero()
	var aim := Vector3(0,0,-2)
	var cursor: Vector2 = lab.session.room.camera.unproject_position(aim)
	p.set_replay_input(move,cursor,true,shoot,false,pulse)
	await physics_frame
	min_hp = mini(min_hp,lab.session.combat.hp)
	max_floor = maxi(max_floor,lab.session.grid.floor_at(str(lab.session.card),p.position))

func walk(x: float,z: float) -> void:
	for i in 240:
		var offset := Vector2(x-hero().position.x,z-hero().position.z)
		if offset.length() < 0.23:
			await tick()
			return
		await tick(offset.normalized())
	check("reach "+str(Vector2(x,z)),false)

func cleanse() -> void:
	for i in 420:
		if lab.session.resources.energy >= 30.0 and lab.session.logic_seconds >= lab.session.resources.pulse_ready:
			break
		await tick()
	await tick(Vector2.ZERO,false,true)
	await tick()

func target() -> void:
	for i in 120:
		if lab.session.combat.targets.object.hp <= 0:
			break
		await tick(Vector2.ZERO,true)
	await tick()
	check("actual white shots killed "+str(lab.session.card)+" target",not lab.active_targets.object.visible)

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev,true)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	lab = Lab.instantiate()
	lab.lab_root = out.path_join("isolated-slot")
	root.add_child(lab)
	key(KEY_2)
	bind_room()
	key(KEY_V)
	check("R1 cannot advance before real goals",lab.current_room() == "R1")
	await target()
	await walk(-4,1)
	await cleanse()
	await walk(5,-3)
	await cleanse()
	check("R1 files and empty required live roster succeeded",lab.session.mission.status == "success")
	var world = lab.session.grid
	var carried: float = lab.session.resources.energy
	snapshot("R1 success")
	key(KEY_V)
	check("G2 V carries actual world and balance into R2",lab.current_room() == "R2" and world == lab.session.grid and is_equal_approx(carried,lab.session.resources.energy))
	bind_room()
	await walk(-4,0)
	check("R2 active dangerous position took damage",min_hp < 5)
	await cleanse()
	await walk(4,1)
	check("entered inertia while task still active",hero().response_scale < 0.6)
	await cleanse()
	await target()
	check("R2 becomes safe after defeat",lab.session.mission.status == "success")
	snapshot("R2 success")
	key(KEY_V)
	check("G2 entered R3 with prior world",lab.current_room() == "R3" and world == lab.session.grid)
	bind_room()
	await target()
	await walk(0,-5)
	await cleanse()
	await walk(6,3)
	await cleanse()
	check("R3 >=80% under accepted D04 A",lab.session.grid.progress("R3") >= 0.8 and lab.session.mission.status == "success" and lab.session.mission.d04 == "A")
	snapshot("R3 success")
	key(KEY_6)
	key(KEY_Q)
	bind_room()
	check("G6 mixed option binds actual R5 guard and four rotating targets",lab.current_room() == "R5" and lab.session.infection_view.functions.has("R5") and lab.session.combat.targets.size() == 4)
	var s = lab.session
	# Move through the existing guard supply and spend actual energy. Any
	# graze comes from the same settled emitter projectiles as the lab.
	for i in 50:
		await tick(Vector2.RIGHT,true)
	await walk(4,4)
	snapshot("mixed supply and terrain")
	check("actual motion sampled both floor bits and damage",max_floor == 3 and min_hp < 5)
	check("declared local supply deposited and active shots settled",s.mission.supply_active and ledger.get("supply",0.0) > 0 and s.combat.shots.size() >= 40)
	await cleanse()
	check("paid pulse cleans mixed cells",s.grid.floor_at("R5",hero().position) == 0 and ledger.get("pulse",0)>0)
	snapshot("mixed pulse")
	# One controlled N lane passes 0.90 cells beside the real player;
	# contact and graze receipts still come from the formal resolver.
	s.combat.spawn_shot("n",hero().position+Vector3(0.90,0.58,-2.0),Vector3.BACK,s.logic_seconds,6.0,1,2.0)
	for i in 60:
		await tick(Vector2.ZERO,true)
	check("mixed paid shots and safe graze exit credited on real account",counts.get("graze",0)>0 and counts.get("shot",0)>5 and counts.get("supply",0)>0)
	snapshot("mixed graze")
	key(KEY_3)
	bind_room()
	for i in 1870:
		await physics_frame
		if lab.session.mission.status != "active":
			break
	check("unintercepted R5 attacks can fail node with player alive",lab.session.mission.reason == "node_destroyed" and lab.session.combat.hp > 0)
	snapshot("standalone G3 node terminal")
	key(KEY_5)
	var original: WeakRef = weakref(lab.core)
	check("G5 starts at measured 1.50 candidate",is_equal_approx(lab.core.get_node("Movement").shape.radius,1.50))
	key(KEY_Q)
	var model := lab.core.get_node_or_null("PandaCore/Model") as Node3D
	check("Q rebuilds at 1.20 with same frozen view",original.get_ref()==null and is_equal_approx(lab.core.get_node("Movement").shape.radius,1.20) and lab.core.has_node("PandaCore/Reference/LaunchPlane") and model != null and not model.find_children("*","MeshInstance3D",true,false).is_empty())
	key(KEY_Q)
	check("Q returns to 1.50 radius",is_equal_approx(lab.core.get_node("Movement").shape.radius,1.50))
	var f := FileAccess.open(out.path_join("playable.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"checks":checks,"errors":errors,"states":rows},"  ",true,true))
	f.close()
	lab.free()
	quit(int(not errors.is_empty()))
