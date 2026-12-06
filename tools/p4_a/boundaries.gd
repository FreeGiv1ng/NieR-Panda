extends SceneTree

const Session := preload("res://scripts/core/game_session.gd")
const Spec := preload("res://scripts/world/room_spec.gd")
const Recovery := preload("res://scripts/recovery/run_recovery.gd")
const Space := preload("res://scripts/recovery/recovery_space.gd")
const DT := 1.0/60.0
const POINT := Vector3(-3,0,-2)
const CHILD := Vector3(3,0,-2)
var session: Session
var checks := []
var events := []
var scenario := ""


func _initialize() -> void:
	run.call_deferred()


func begin(label: String, first: float, sentinel := true, species := "N01", copies := {}, pattern := "N") -> void:
	scenario = label
	session.stop()
	var spec := Spec.new()
	spec.card = &"R4"
	session.start(spec, 917)
	session.set_physics_process(false)
	session.room.get_node("Cleaner").set_replay_enabled(true)
	session.combat.resolved.connect(func(e): events.append([scenario,e.duplicate(true)]))
	var settings := {"hp":1}
	if species == "N01":
		settings.first = first
		settings.pattern = pattern
	var roster := [{"key":"source","kind":species,"point":POINT,"overrides":settings}]
	if sentinel:
		roster.append({"key":"anchor","kind":"S-V02","point":Vector3(-6,0,1)})
	check("install", session.deploy_enemies(roster, {}, copies))
	session.deployment.changed.connect(func(e): events.append([scenario,e.duplicate(true)]))


func check(label: String, ok: bool) -> void:
	checks.append([scenario,label,ok])


func tick() -> void:
	session._physics_process(DT)


func bullet(point: Vector3, at: float) -> int:
	return session.combat.spawn_paid_player(point + Vector3.UP * 0.58, Vector3.RIGHT, at, func(): return true)


func count_event(type: String, field := "", expected := "") -> int:
	var total := 0
	for row in events:
		var e: Dictionary = row[1]
		if row[0] == scenario and e.type == type and (field == "" or e.get(field) == expected):
			total += 1
	return total


func checkpoint_case() -> void:
	scenario = "checkpoint reload reinstalls actual protection"
	session.stop()
	var spec := Space.new()
	spec.card = &"STORY"
	session.start(spec,917)
	var slot := OS.get_cmdline_user_args()[0].get_basename()+"-isolated-slot"
	var flow := Recovery.new(session,slot)
	session.room.get_node("Cleaner").position = Vector3.ZERO
	flow.acknowledge_story()
	flow.preview()
	var stored := flow.confirm()
	check("real CP-01 written",stored)
	if not stored:
		return
	var roster := [{"key":"core","kind":"S-V02","point":POINT,"overrides":{"hp":1}},
			{"key":"unit","kind":"N01","point":CHILD}]
	check("enter first generation",flow.transition("R1") and session.deploy_enemies(roster,{"unit":"core"}))
	var old_actor: WeakRef = weakref(session.deployment.actors.core)
	var old_generation := session.generation
	bullet(POINT,0.001)
	bullet(CHILD,0.003)
	tick()
	check("first generation unprotected",session.combat.targets.unit.hp == 11)
	check("retry through committed slot",flow.retry() and session.card == &"STORY" and old_actor.get_ref() == null)
	check("deploy again after recovery",flow.transition("R1") and session.deploy_enemies(roster,{"unit":"core"}))
	bullet(CHILD,0.001)
	tick()
	check("fresh core blocks white shot",session.combat.targets.unit.hp == 12 and session.combat.targets.core.hp == 1
			and session.combat.shots.is_empty() and session.generation == old_generation+2)


func run() -> void:
	session = Session.new()
	root.add_child(session)
	for first in [0.008, DT]:
		for offset in [-0.001, -0.00000005, 0.0, 0.00000005, 0.001]:
			begin("fire %.12f death offset %.12f" % [first,offset],first)
			bullet(POINT,first+offset)
			tick()
			tick()
			check("target killed by white shot", session.combat.targets.source.hp == 0)
			var emitted: int = count_event("shot","kind","n")
			check("birth requires survival of settled group", emitted == (1 if offset > 0.0000001 else 0))
			check("existing volley remains after source death", session.combat.shots.size() == emitted)
	for offset in [-0.001,0.0,0.001]:
		begin("last target %.4f" % offset,0.008,false)
		bullet(POINT,0.008+offset)
		tick()
		check("terminal clears live shots", session.mission.status == "success" and session.combat.shots.is_empty())
		check("no post-success shot", count_event("shot","kind","n") == (1 if offset > 0 else 0))
		begin("player death %.4f" % offset,0.008)
		var player_point: Vector3 = session.room.get_node("Cleaner").position
		session.combat.spawn_shot("n",player_point,Vector3.RIGHT,0.008+offset,0,5)
		tick()
		check("failure at true instant", session.mission.status == "failure" and absf(session.logic_seconds-(0.008+offset)) < 1e-10)
		check("death truncates firing",count_event("shot","kind","n") == (2 if offset > 0 else 1))
	for offset in [-0.001,0.0,0.001]:
		var copies := {"source":{"points":[CHILD],"first":0.001,"interval":2.0,"warning":0.009}}
		begin("copy death %.4f" % offset,0,false,"S-V01",copies)
		bullet(POINT,0.010+offset)
		tick()
		var born: bool = session.deployment.room_count == 1
		check("source death before or at activation cancels", born == (offset > 0))
		check("actual child controls mission", (session.mission.status == "active") == born)
		check("no outstanding reservation", session.deployment.pending.is_empty())
	begin("new target intersects only live shot",0.5)
	var wave := {"key":"wave","kind":"N04","overrides":{"hp":2}}
	check("reserve", session.deployment.request_wave(wave,[CHILD],0.0,0.01))
	bullet(CHILD,0.0)
	# One player's projectile remains over the future activation point.
	# A second projectile crosses it and expires before a target exists.
	var gone := bullet(CHILD,0.0)
	session.combat.shots[gone].expires = 0.006
	tick()
	check("only still-live shot hits",session.combat.targets.wave.hp == 1 and count_event("target_hit","target","wave") == 1)
	check("newborn moved only after activation", absf(session.combat.targets.wave.point.distance_to(CHILD)-3*(DT-0.010)) < 0.000002)
	var old_gen := session.generation
	var weak: WeakRef = weakref(session.deployment.actors.wave)
	var old_world: WeakRef = weakref(session.combat)
	var detached = session.deployment
	begin("retry",0.1)
	check("fresh sender, old references released",session.generation == old_gen+1 and weak.get_ref()==null and old_world.get_ref()==null)
	check("old deployment closed",is_inf(detached.next_due()) and detached.actors.is_empty() and detached.pending.is_empty())
	check("new accounts and targets",session.resources.energy == 100 and session.combat.shots.is_empty() and not session.combat.targets.has("wave"))
	for pattern in ["N","Y"]:
		begin("new emitter first volley " + pattern,0.5)
		check("reserve instant shooter",session.deployment.request_wave({"key":"instant","kind":"N01",
				"overrides":{"hp":1,"first":0.0,"pattern":pattern}},[CHILD],0.0,0.01))
		bullet(CHILD,0.010)
		tick()
		check("birth overlap kills before first volley",session.combat.targets.instant.hp == 0
				and count_event("shot","kind",pattern.to_lower())==0)
	begin("surviving emitter cancels simultaneous white shot",0.008,true,"N01",{},"Y")
	# Move an already registered independent target into the emitter's muzzle.
	# Both contacts are real, while the shooter is outside the white hit box.
	var peer := Transform3D(Basis.IDENTITY, POINT + Vector3.RIGHT*0.8)
	session.combat.targets.anchor.pose = peer
	session.combat.targets.anchor.next_pose = peer
	session.combat.targets.anchor.point = peer.origin
	# A tangential player box can reach both the orb and its shooter. Give
	# the emitter non-lethal health so a surviving same-time volley is certain.
	session.combat.targets.source.hp = 2
	bullet(POINT + Vector3.RIGHT*0.45,0.008)
	tick()
	check("cancel owns both shots before peer hit",count_event("cancel") == 1 and session.combat.targets.anchor.hp == 8
			and session.combat.targets.source.hp == 2)
	for offset in [-0.001,0.0,0.001]:
		begin("pulse vs actual birth %.4f" % offset,0.008,true,"N01",{},"Y")
		session.combat.request_pulse(0.008+offset,POINT)
		tick()
		check("pulse includes shots born by its actual instant",session.combat.shots.size() == (1 if offset < 0 else 0))
		check("one authoritative pulse observation",count_event("pulse") == 1)
	checkpoint_case()
	session.stop()
	session.free()
	var failed := checks.filter(func(row): return not row[2])
	var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"events":events,"failed":failed},"\t",true,true)+"\n")
	file.close()
	print("P4-A12 checks=", checks.size(), " failures=", failed)
	quit(int(not failed.is_empty()))
