extends SceneTree

# Isolated starting positions and trajectories. Every tick, shot, hit, node,
# pulse and roster below runs through the production session and combat solver.
const Session := preload("res://scripts/core/game_session.gd")
const Spec := preload("res://scripts/world/room_spec.gd")
const Actor := preload("res://scripts/enemies/enemy_actor.gd")
const T := preload("res://scripts/combat/tuning.gd")
const DT := 1.0 / 60.0
var s := Session.new()
var section := ""
var report := []
var events := []
var raw: FileAccess
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func row(kind: String, pos := Vector3.ZERO, cfg := {}, id := "subject") -> Dictionary:
	return {"key": id, "kind": kind, "point": pos, "required": true, "overrides": cfg}


func check(label: String, ok: bool, actual: Variant = null) -> void:
	report.append({"case": section, "check": label, "passed": ok, "observed": actual})
	if not ok:
		failures += 1
		print("FAIL ", section, " ", label, " ", actual)


func record(e: Dictionary) -> void:
	events.append(e.duplicate(true))
	raw.store_line(JSON.stringify({"case":section, "event":e}, "", true, true))


func begin(label: String, rows: Array, room := &"R4", protections := {}) -> bool:
	s.stop()
	section = label
	events.clear()
	var spec := Spec.new()
	spec.card = room
	if not s.start(spec, 147):
		check("start", false)
		return false
	s.set_physics_process(false)
	s.room.get_node("Cleaner").set_replay_enabled(true)
	s.combat.resolved.connect(record)
	var ok := s.deploy_enemies(rows, protections)
	check("deploy", ok)
	return ok


func ticks(n: int) -> void:
	for i in n:
		s._physics_process(DT)


func of_type(kind: String) -> Array:
	return events.filter(func(e): return e.type == kind)


func player() -> Node3D:
	return s.room.get_node("Cleaner")


func pay_shot(origin: Vector3, direction: Vector3) -> int:
	var at := s.logic_seconds
	return s.combat.spawn_paid_player(origin + Vector3.UP * T.SHOT_HEIGHT, direction, at,
			func(): return s.resources.request("shot", at))


func identity() -> void:
	var kinds := ["N01","N02","N03","N03-R","N04","N04-S","S-V01","S-V02"]
	var scenes := ["block_black","cylinder","cylinder","cylinder","block_black","block_shield","sphere","sphere"]
	var rows := []
	for i in kinds.size():
		rows.append(row(kinds[i],Vector3(-6 + (i % 4) * 4,0,-5 + int(i/4) * 4),{},kinds[i]))
	if not begin("A01",rows):
		return
	check("eight separate keys",s.combat.targets.size() == 8 and s.mission.required.size() == 8 and s.mission.roster_sealed)
	for i in kinds.size():
		var actor: Actor = s.deployment.actors[kinds[i]]
		var path := actor.view.model.scene_file_path
		check(kinds[i]+" packaged model and body", path == "res://assets/models/p2_c/%s.tscn" % scenes[i] and actor.key == kinds[i] and s.combat.targets[kinds[i]].hp == actor.cfg.hp, path)
	var dup := Actor.new()
	s.room.add_child(dup)
	check("duplicate refused before overwrite",not dup.setup(s.combat,"N04","N01",Vector3.ZERO,0) and s.combat.targets["N04"].hp == 10)
	dup.free()


func aim_and_cadence() -> void:
	for kind: String in ["N01","N02","N03"]:
		if not begin("A02 "+kind,[row(kind,Vector3.ZERO,{"first":0.075})]):
			continue
		var a: Actor = s.deployment.actors.subject
		var p0 := Vector3(3,0,4)
		player().position = p0
		ticks(6)
		var first := of_type("shot")
		var count: int = {"N01":1,"N02":5,"N03":16}[kind]
		check("first salvo cardinality", first.size() == count, first.size())
		if first.size() != count:
			continue
		var base := Vector3.FORWARD if kind == "N03" else p0.normalized()
		for i in count:
			var angle := TAU * i / count if kind == "N03" else deg_to_rad(-30.0 + i * 15.0) if kind == "N02" else 0.0
			check("first ray %d" % i, absf(first[i].time-0.075)<1e-9 and first[i].direction.distance_to(base.rotated(Vector3.UP,angle)) < 0.00001, first[i].direction)
		var remaining: int = ceili((a.next_fire - s.logic_seconds) / DT) + 1
		player().position = Vector3(-4,0,-3)
		ticks(remaining)
		var shots := of_type("shot")
		check("second volley count and period",shots.size()==2*count and absf(shots[count].time-first[0].time-a.cfg.period)<1e-8, shots.size())
		if shots.size() == 2*count and kind != "N03":
			check("next shot locks new player position",shots[count + int(count/2)].direction.distance_to(Vector3(-0.8,0,-0.6)) < 0.00001,shots[count + int(count/2)].direction)


func grouping() -> void:
	var rows := [row("N01",Vector3(-3,0,0),{"first":0.05,"period":0.50},"a"),
			row("N01",Vector3(0,0,-3),{"first":0.05,"period":0.50},"b"),
			row("N01",Vector3(3,0,0),{"first":0.30,"period":0.50},"c")]
	if not begin("A02 synchronized groups and stagger",rows):
		return
	ticks(35)
	var births := {}
	for shot: Dictionary in s.combat.shots.values():
		if not births.has(shot.source_key):
			births[shot.source_key] = []
		births[shot.source_key].append(shot.born)
	check("staggered group relative to synchronized pair",births == {"a":[0.05,0.55],"b":[0.05,0.55],"c":[0.30]},births)
	if begin("A02 sample moving player inside tick",[row("N01",Vector3.ZERO,{"first":0.008})]):
		player().position = Vector3(0,0,3)
		player().set_replay_input(Vector2.RIGHT,Vector2(960,540))
		ticks(1)
		var seg: Dictionary = player().motion_path[0]
		var wanted: Vector3 = seg.from.lerp(seg.to,0.008/DT)
		var shot: Dictionary = of_type("shot")[0]
		check("shot aims into swept segment",shot.direction.distance_to(wanted.normalized()) < 1e-6 and wanted.distance_to(seg.to)>0.0001,{"from":seg.from,"to":seg.to,"direction":shot.direction,"expected":wanted.normalized()})


func patterns() -> void:
	var expected := {"Y":["yyyy","yyyy"],"N":["nnnn","nnnn"],"YNYN":["ynyn","ynyn"],
			"YYNN":["yynn","yynn"],"round":["yyyy","nnnn"],"combined":["ynyn","nyny"]}
	for pattern: String in expected:
		if not begin("A03 "+pattern,[row("N03",Vector3.ZERO,{"first":0.05,"count":4,"period":0.25,"ring_offset_degrees":45.0,"pattern":pattern})]):
			continue
		ticks(20)
		var shots := of_type("shot")
		check("two rings",shots.size()==8,shots.size())
		if shots.size() != 8:
			continue
		var groups := ["",""]
		for i in 8:
			var shot: Dictionary = s.combat.shots[shots[i].id]
			groups[int(i/4)] += shot.kind
			check("fixed flight attribute %d" % i, shot.kind == shots[i].kind and shot.interceptable == (shot.kind=="y") and shot.pos.distance_to(shot.origin+shot.dir*shot.speed*(s.logic_seconds-shot.born))<0.00001)
		check("attribute matrix",groups==expected[pattern],groups)
		check("adjacent ring phase",absf(rad_to_deg(shots[0].direction.angle_to(shots[4].direction))-45)<0.001)
	if begin("A03 intercept and graze",[row("N01",Vector3.ZERO,{"first":0.05})]):
		player().position = Vector3(0,0,5)
		ticks(6)
		pay_shot(Vector3(0,0,3),Vector3.FORWARD)
		ticks(20)
		check("white cancels actor's Y",of_type("cancel").size()==1)
	if begin("A03 graze exit",[row("N01",Vector3.ZERO,{"first":0.05,"pattern":"N","period":8.0})]):
		player().position = Vector3(0,0,6)
		ticks(6)
		player().position = Vector3(1.0,0,3.0)
		s.resources.energy = 5.0
		ticks(65)
		check("actual N earned one graze after leaving",of_type("graze_reward").size()==1 and s.combat.hp==5, of_type("graze_reward"))


func rotor() -> void:
	if not begin("A04",[row("N03-R",Vector3.ZERO,{"pattern":"combined"})]):
		return
	ticks(214)
	var shots := of_type("shot")
	check("twelve active salvos",shots.size()==48,shots.size())
	for i in shots.size():
		var at := 0.5 + 0.25 * int(i/4)
		var want := Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(45*at + 90*(i%4)))
		check("ray %d timing/direction" % i, absf(shots[i].time-at)<1e-8 and shots[i].direction.distance_to(want)<0.00001)
	var remaining := s.combat.shots.size()
	check("residual shots during rest",remaining>0,{"at":s.logic_seconds,"remaining":remaining})
	for shot: Dictionary in s.combat.shots.values():
		check("straight residual %d" % shot.id,shot.pos.distance_to(shot.origin+shot.dir*5*(s.logic_seconds-shot.born))<0.00001)
	ticks(118)
	shots = of_type("shot")
	check("first salvo after rest",shots.size()==52 and absf(shots[48].time-5.5)<1e-8,shots.size())


func schedule_limits() -> void:
	section = "A04 schedule representability"
	for bad: Dictionary in [{"active_time":1e-100,"rest_time":0.0},{"active_time":1e308,"rest_time":1e308}]:
		check("reject non-progressing or overflowing cycle",Actor.Catalog.config("N03-R",bad).is_empty(),bad)
	check("small supported cycle",not Actor.Catalog.config("N03-R",{"active_time":0.01,"rest_time":0.01}).is_empty())
	if begin("A04 absolute deadline resolution",[row("N03-R",Vector3.ZERO,{"first":1e17})]):
		var a: Actor = s.deployment.actors.subject
		a.fire(1e17,Vector3.BACK)
		check("last representable firing ends schedule instead of redispatching",a.volley==1 and not is_finite(a.next_fire),a.volley)


func pursuit() -> void:
	if not begin("A05",[row("N04",Vector3(0,0,-1))]):
		return
	player().position = Vector3(0,0,1)
	ticks(120)
	var t: Dictionary = s.combat.targets.subject
	check("pursuer reached player",t.point.distance_to(player().position)<0.0001,t.point)
	check("persistent overlap damages again after immunity",of_type("damage").size()==2 and s.combat.hp==3,of_type("damage"))
	check("no enemy shots",of_type("shot").is_empty())
	var start: Vector3 = player().position
	player().set_replay_input(Vector2.RIGHT,Vector2(960,540))
	ticks(20)
	check("ordinary movement exits overlap",player().position.x>start.x+1.5,player().position)
	player().set_replay_input(Vector2.LEFT,Vector2(960,540),true,false,true)
	ticks(11)
	check("dash crosses pursuer",player().position.x<t.point.x-0.5,player().position)
	if begin("A05 wall",[row("N04",Vector3(8,0,0))]):
		player().position = Vector3(10,0,0)
		ticks(80)
		t = s.combat.targets.subject
		check("wall clearance with player closer to wall",absf(t.point.x-9.74)<0.0001,t.point)


func shield() -> void:
	var cases := [
		["front",Vector3(0,0,-2),Vector3.BACK,"white"],["rear",Vector3(0,0,2),Vector3.FORWARD,"black"],
		["side black",Vector3(-2,0,0.35),Vector3.RIGHT,"black"],["side white low",Vector3(-2,0,-0.34),Vector3.RIGHT,"white"],
		["same seam",Vector3(-2,0,-0.105),Vector3.RIGHT,"white"],
		["born black",Vector3(0,0,0.35),Vector3.RIGHT,"black"],["born white",Vector3(0,0,-0.34),Vector3.RIGHT,"white"],
		["born both",Vector3(0,0,-0.105),Vector3.RIGHT,"white"],["outside silhouette",Vector3(-2,0,-0.50),Vector3.RIGHT,""]]
	for c: Array in cases:
		if not begin("A06 "+str(c[0]),[row("N04-S",Vector3.ZERO,{"move_speed":0.0,"turn_degrees":0.0})]):
			continue
		pay_shot(c[1],c[2])
		ticks(14)
		var hits := of_type("target_hit")
		check("earliest actual mesh and hp",hits.is_empty() if c[3]=="" else hits.size()==1 and hits[0].part==c[3] and hits[0].hp==(11 if c[3]=="black" else 12), hits)
		if c[0] in ["same seam","born both"]:
			check("both parts reported",hits.size()==1 and hits[0].parts.size()==2)
	if begin("A06 moving shield",[row("N04-S")]):
		player().position = Vector3(2,0,2)
		pay_shot(Vector3(0,0,2),Vector3.FORWARD)
		ticks(12)
		var hits := of_type("target_hit")
		check("active pursuit exposes black to rear shot",hits.size()==1 and hits[0].part=="black",hits)
		var pose: Transform3D = s.combat.targets.subject.pose
		check("moving while turning at reference speed",absf(rad_to_deg(pose.basis.get_euler().y)+18.0)<0.01 and absf(pose.origin.length()-0.52)<0.001,pose)


func guard() -> void:
	for kind: String in ["N01","N02"]:
		for i in 4:
			var aim_node := i%2==0
			var eligible := i<2
			var attr := "Y" if i in [1,2] else "N"
			var opts := {"aim":"node" if aim_node else "player","intended_target":"player" if aim_node else "node",
					"node_damage_allowed":eligible,"pattern":attr,"first":0.04,"period":8.0}
			if kind=="N02":
				opts.fan_degrees = 10.0
			if not begin("A11 %s %d" % [kind,i],[row(kind,Vector3.ZERO,opts)],&"R5"):
				continue
			player().position = Vector3(4,0,0)
			ticks(4)
			var shots := of_type("shot")
			check("attribute and intent",not shots.is_empty() and s.combat.shots.values().all(func(b): return b.node_damage_allowed==eligible and b.intended_target==opts.intended_target and b.kind==attr.to_lower()))
			var center: Vector3 = shots[int(shots.size()/2)].direction
			check("aim independent",center.distance_to(Vector3.BACK if aim_node else Vector3.RIGHT)<0.0001,center)
			ticks(55)
			var hits := of_type("node_hit").size()
			var want := (5 if kind=="N02" else 1) if eligible and aim_node else 0
			check("real node damage by qualification and trajectory", hits==want and s.mission.integrity==6-want,{"hits":hits,"integrity":s.mission.integrity})


func presentation() -> void:
	if not begin("A10 protection feedback",[row("S-V02",Vector3(-3,0,0),{"hp":1},"core"),row("N01",Vector3.ZERO,{"first":2.0},"subject")],&"R4",{"subject":"core"}):
		return
	var v = s.deployment.actors.subject.view
	check("actual link, mesh shell and white protected parts",v._grid.visible and v._link != null and v._meshes[0].material_override==v._white and v._grid.get_child_count()==0)
	pay_shot(Vector3(0,0,1.6),Vector3.FORWARD)
	ticks(5)
	check("local contact fragments",v._impact!=null and v._impact.visible and v._hit_point.distance_to(Vector3(0,T.SHOT_HEIGHT,0.55))<0.05,v._hit_point)
	pay_shot(Vector3(-3,0,1.0),Vector3.FORWARD)
	ticks(2)
	check("core killed during hit flash restores original body and stops relation",s.combat.targets.core.hp==0 and not v._grid.visible and not v._link.visible and v._meshes[0].material_override==v._materials[0])
	check("lethal hit drives original model retirement and fragments",not s.deployment.actors.core.view.model.visible and s.deployment.actors.core.view._death.visible)


func run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	raw = FileAccess.open(folder.path_join("events.jsonl"),FileAccess.WRITE)
	root.add_child(s)
	identity()
	aim_and_cadence()
	grouping()
	patterns()
	rotor()
	schedule_limits()
	pursuit()
	shield()
	guard()
	presentation()
	s.stop()
	root.remove_child(s)
	s.free()
	raw.close()
	var out := FileAccess.open(folder.path_join("checks.json"),FileAccess.WRITE)
	out.store_line(JSON.stringify({"checks":report,"failed":failures,"engine":Engine.get_version_info().string},"  ",true,true))
	out.close()
	print("P4-A actor checks ",report.size()-failures,"/",report.size())
	quit(1 if failures else 0)
