extends SceneTree

# Drive the production scene on its own physics clock. Readbacks and aim use
# the same live actors, walls, camera, input latches and UI as a normal run.
const FRAMES := preload("res://scripts/world/infection_config.gd").FRAMES
const DT := 1.0 / 60.0
var campaign: Node
var s
var flow
var ui
var sampler
var folder: String
var slot: String
var mode := "main"
var journal: FileAccess
var steps := 0
var frames := 0
var checks := []
var failures := []
var releases := []
var counts := {}
var rounds := {}
var hits := {}
var abilities := {}
var phase_log := []
var observed_generation := -1
var grid_revision := -1
var observed_deployment: WeakRef

var last_phase := ""
var scenario := "start"
var previous_room: WeakRef
var previous_account: RefCounted
var seen_parts := {}

func _initialize() -> void:
	process_frame.connect(func(): frames += 1)
	run.call_deferred()

func encode(v: Variant) -> Variant:
	if v is Vector2 or v is Vector2i: return [v.x,v.y]
	if v is Vector3: return [v.x,v.y,v.z]
	if v is Plane: return [encode(v.normal),v.d]
	if v is Transform3D: return [encode(v.origin),encode(v.basis.x),encode(v.basis.y),encode(v.basis.z)]
	if v is Dictionary:
		var result := {}
		for k in v: result[k] = encode(v[k])
		return result
	if v is Array: return v.map(encode)
	if v is PackedVector2Array or v is PackedVector3Array: return Array(v).map(encode)
	if v is float and not is_finite(v): return str(v)
	return v

func note(kind: String, value: Variant) -> void:
	if journal: journal.store_line(JSON.stringify({"tick":steps,"kind":kind,"data":encode(value)},"",true,true))

func check(label: String, ok: bool, actual: Variant = null) -> bool:
	checks.append({"case":scenario,"check":label,"passed":ok,"actual":encode(actual)})
	if not ok:
		failures.append(label)
		print("FAIL ",label," at ",where()," actual=",actual)
	return ok

func where() -> Array:
	if s == null or not s.active(): return []
	return [str(s.card),flow.phase,s.mission.status,pos(),s.combat.hp,ui.page]

func pos() -> Vector2:
	var p: Vector3 = s.room.get_node("Cleaner").position
	return Vector2(p.x,p.z+float(FRAMES[str(s.card)][1]))

func combat_event(e: Dictionary) -> void:
	var key := str(s.card)+"/"+str(e.type)+"/"+str(e.get("kind",""))
	counts[key] = counts.get(key,0)+1
	if e.type == "target_hit":
		var h := str(e.target)+"/"+str(e.amount)
		hits[h] = hits.get(h,0)+1
	note("combat",e)

func energy_event(raw: Dictionary) -> void:
	var row := raw.duplicate()
	if row.session_id != s.get_instance_id(): check("resource sender",false)
	if row.accepted: abilities[row.kind] = abilities.get(row.kind,0)+1
	row.session_id = "GameSession"
	note("receipt",row)

func observe_room() -> void:
	if s.generation != observed_generation:
		if previous_room:
			var released := previous_room.get_ref() == null
			var closed: bool = not previous_account.active
			releases.append([observed_generation,released,closed])
		previous_room = weakref(s.room)
		previous_account = s.resources
		observed_generation = s.generation
		grid_revision = -1
		s.room.get_node("Cleaner").set_replay_enabled(true)
		s.combat.resolved.connect(combat_event)
		s.resources.recorded.connect(energy_event)
		seen_parts.clear()
	if s.deployment != null and (not observed_deployment or observed_deployment.get_ref()!=s.deployment):
		observed_deployment = weakref(s.deployment)
		s.deployment.changed.connect(func(e): note("deployment_event",e))
	var tag := str(s.card)+"/"+str(flow.phase)
	if tag != last_phase:
		last_phase = tag
		phase_log.append([steps,tag])
		note("phase",where())

func record() -> void:
	observe_room()
	if s.deployment:
		for shot in s.combat.shots.values():
			if shot.has("source_key"):
				var volleys: Dictionary = rounds.get_or_add(shot.source_key,{})
				var bullets: Dictionary = volleys.get_or_add(shot.volley,{})
				bullets[shot.slot] = [shot.kind,shot.born,shot.dir]
	if not journal: return
	if grid_revision != s.grid.revision:
		grid_revision = s.grid.revision
		note("world",{"generation":s.generation,"revision":grid_revision,"snapshot":s.grid.snapshot()})
	var shots := []
	for source in s.combat.shots.values():
		var flight: Dictionary = source.duplicate()
		flight.view = [s.generation,flight.id]
		shots.append(flight)
	var targets := {}
	for id in s.combat.targets:
		var t: Dictionary = s.combat.targets[id].duplicate()
		if not seen_parts.has(id):
			note("target_geometry",[s.generation,id,t.parts])
			seen_parts[id] = true
		t.parts = [s.generation,id]
		targets[id] = t
	var actors := {}
	if s.deployment:
		for id in s.deployment.actors:
			var a = s.deployment.actors[id]
			actors[id] = [a.kind,a.born,a.next_fire,a.volley,a.death_at]
	var player = s.room.get_node("Cleaner")
	var r = s.resources
	note("step",{"generation":s.generation,"card":s.card,"phase":flow.phase,"modal":flow.modal,"ui":ui.page,
		"step":s.physics_step,"time":s.logic_seconds,"sector_pos":pos(),"position":player.position,
		"motion":[player.motion_velocity,player.motion_path,player.aim_direction,player.dash_until,player.response_scale],
		"camera":s.room.camera.global_transform,"shots":shots,"targets":targets,"actors":actors,
		"hp":[s.combat.hp,s.combat.max_hp,s.combat.protected_until,s.combat.failed,s.combat.failed_at],
		"energy":[r.energy,r.attacking,r.clock,r.fast_after,r.pulse_ready,r.active],
		"mission":s.mission.export_state(s.logic_seconds),"world_revision":grid_revision,"gates":flow.closed_gates,
		"deployment":s.deployment.snapshot() if s.deployment else {},"p01":s.grid.access_ready("P-01"),
		"repair":[s.grid.function_state("H-01"),s.grid.function_state("H-02")]})

func tick(move := Vector2.ZERO, aim := Vector3.ZERO, fire := false, dash := false, pulse := false) -> void:
	var axes := Vector2(signf(move.x) if absf(move.x)>0.28 else 0.0,signf(move.y) if absf(move.y)>0.28 else 0.0)
	move = axes.normalized()
	var player = s.room.get_node("Cleaner")
	var pointer: Vector2 = s.room.camera.unproject_position(s.room.to_global(aim))
	player.set_replay_input(move,pointer,true,fire,dash,pulse)
	note("input",[move,pointer,true,fire,dash,pulse])
	await physics_frame
	steps += 1
	record()

func key(code: Key) -> void:
	note("key",OS.get_keycode_string(code))
	for pressed in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		root.push_input(e,true)

func press_button(caption: String) -> bool:
	for button: Button in ui.find_children("*","Button",true,false):
		if button.is_visible_in_tree() and button.text == caption:
			button.grab_focus()
			key(KEY_ENTER)
			note("button",caption)
			return true
	return check("visible button "+caption,false,ui.page)

func walk(point: Vector2, limit := 430) -> bool:
	for i in limit:
		var delta := point-pos()
		if delta.length()<0.14: return true
		if flow.failure_reason() != "": break
		var axes := Vector2(signf(delta.x) if absf(delta.x)>0.09 else 0.0,signf(delta.y) if absf(delta.y)>0.09 else 0.0)
		await tick(axes)
	return check("walk "+str(point),false,where())

func idle(n: int) -> void:
	for i in n: await tick()

func resolve_enemies() -> bool:
	for i in 1700:
		var id := ""
		for target in s.combat.targets:
			if s.combat.targets[target].hp>0:
				id = target
				break
		if id == "": return true
		if flow.failure_reason() != "": break
		var aim: Vector3 = s.combat.targets[id].point
		var move := Vector2.ZERO
		if scenario == "R1 files first":
			var path := [Vector2(-8,6),Vector2(-8,-5),Vector2(8,-5),Vector2(8,6)]
			move = pos().direction_to(path[(i/95)%4])
		if id == "R2.N04-S":
			var p: Vector3 = s.room.get_node("Cleaner").position
			var away := Vector2(p.x-aim.x,p.z-aim.z)
			move = (away.orthogonal().normalized()+away.normalized()*clampf(1.6-away.length(),-2,2)).normalized()
		await tick(move,aim,true)
	return check("combat resolved via live controls",false,where())

func pulse_at(point: Vector2) -> bool:
	if not await walk(point): return false
	for i in 360:
		if s.resources.energy>=30 and s.logic_seconds+0.000001>=s.resources.pulse_ready: break
		await tick()
	await tick(Vector2.ZERO,Vector3.FORWARD,false,false,true)
	await tick()
	return true

func live_count() -> int:
	return s.combat.targets.values().filter(func(t): return t.hp>0).size()

func wait_battle(card: String) -> bool:
	for i in 240:
		if s.card==StringName(card) and flow.phase=="battle" and live_count()>0: return true
		if flow.failure_reason()!="": break
		await tick(Vector2.UP)
	return check(card+" active deployment",false,where())

func kill_by_exposure() -> bool:
	var previous := str(s.card)
	for i in 3300:
		if flow.failure_reason()!="": break
		await tick()
	if not check(previous+" actual lethal contact",flow.failure_reason()=="player_dead",where()): return false
	# Failure UI observes the terminal result on a render frame.
	for i in 6:
		if ui.page=="failure": break
		await tick()
	if not press_button("重新执行"): return false
	observe_room()
	return check(previous+" retry restores live state",s.combat.hp==5 and s.resources.energy==100 and
		s.combat.shots.is_empty() and flow.failure_reason()=="" and not s.suspended,where())

func teaching() -> bool:
	scenario = "teaching"
	if not await wait_battle("T1"): return false
	if mode=="branches":
		if not await kill_by_exposure() or not await wait_battle("T1"): return false
	var start_shots: int = counts.get("T1/shot/y",0)
	if not await resolve_enemies(): return false
	await idle(2)
	check("first shot can finish T1 before enemy fire",s.mission.status=="success" and counts.get("T1/shot/y",0)==start_shots)
	var t1_hp: int = s.combat.hp
	await tick(Vector2.UP,Vector3.FORWARD,false,true,false)
	if not await walk(Vector2(0,-11.3)): return false
	check("T2 preparation preserves T1 life",s.card==&"T2" and flow.phase=="prepare" and s.combat.hp==t1_hp,where())
	if not await walk(Vector2(0,-5.8)): return false
	check("return to cleared T1",s.card==&"T1" and s.grid.room_terminal("T1")=="success" and live_count()==0,where())
	if not await wait_battle("T2"): return false
	if mode=="branches":
		if not await kill_by_exposure() or not await wait_battle("T2"): return false
	await idle(230)
	if not await resolve_enemies(): return false
	await idle(2)
	check("T2 roster HP paid by three and one real hits",hits.get("T2.N03/1",0)==3 and hits.get("T2.N01/1",0)==1,hits.duplicate())
	check("T2 ended by actual hits",s.mission.status=="success",hits)
	for i in 340:
		if s.card==&"STORY": break
		await tick(Vector2.UP)
	check("separate teaching marker and required story",s.card==&"STORY" and flow.tutorial_completed() and not s.grid.access_ready("P-01"),where())
	return true

func checkpoint() -> bool:
	scenario = "story / checkpoint"
	key(KEY_E)
	await tick()
	if not check("story acknowledged explicitly",s.grid.story_complete(),where()): return false
	if not await walk(Vector2(0,-35)): return false
	key(KEY_E)
	await tick()
	check("portal denied before CP-01",s.card==&"STORY" and flow.slot_info().state=="empty" and not s.grid.access_ready("P-01"),where())
	if not await walk(Vector2(0,-32)): return false
	key(KEY_E)
	var time: float = s.logic_seconds
	await tick(Vector2.LEFT,Vector3.FORWARD,true,true,true)
	check("CP window pauses controls",ui.page=="checkpoint" and s.logic_seconds==time and s.combat.shots.is_empty(),where())
	key(KEY_ESCAPE)
	await tick()
	check("CP cancel preserves empty slot",ui.page=="" and flow.slot_info().state=="empty" and not s.grid.access_ready("P-01"),where())
	key(KEY_E)
	if not press_button("修复并记录"): return false
	await tick()
	var save: Dictionary = flow.slot_info()
	note("save",save)
	return check("CP-01 committed once at 5 HP and full energy",save.state=="checkpoint" and save.snapshot.checkpoint=="CP-01" and s.combat.hp==5 and s.resources.energy==100 and s.grid.access_ready("P-01"),where())

func transfer() -> bool:
	if not await walk(Vector2(0,-35)): return false
	var before: Dictionary = flow.slot_info()
	key(KEY_E)
	for i in 170:
		if s.card==&"R1" and flow.phase=="battle": break
		await tick()
	check("transfer keeps the committed slot identity",before.fingerprint==flow.slot_info().fingerprint and s.grid.access_ready("P-01"))
	return check("P-01 established R1 and three enemies",s.card==&"R1" and live_count()==3 and not s.suspended,where())

func r1(clean_first: bool) -> bool:
	scenario = "R1 files first" if clean_first else "R1 enemies first"
	var cells: int = s.grid.remaining("R1.A").size()+s.grid.remaining("R1.B").size()+s.grid.remaining("R1.C").size()
	check("three intact I-05",cells==15,cells)
	if clean_first:
		if not await pulse_at(Vector2(-5,-3)): return false
		check("direct C leaves B infected",s.grid.infected("R1.B") and not s.grid.infected("R1.C"))
		check("nearby A was also in the first pulse radius",s.grid.is_clean("R1","A"))
		if not await pulse_at(Vector2(5,-3)): return false
		check("files alone insufficient",s.grid.progress("R1")==1 and live_count()==3 and s.mission.status=="active",where())
	if not await resolve_enemies(): return false
	if not clean_first:
		check("enemy deaths alone insufficient",s.mission.status=="active" and s.grid.progress("R1")==0,where())
		if not await pulse_at(Vector2(-3,-7.5)): return false
		check("H-01 cleaned across closed gate without award",not s.grid.infected("LINK-02.H-01") and s.grid.function_state("H-01")!="spent" and s.mission.status=="active",where())
		if not await pulse_at(Vector2(-4,1)): return false
		check("independent A only",s.grid.is_clean("R1","A") and s.grid.infected("R1.B"))
		if not await pulse_at(Vector2(5,-3)): return false
		check("B recursively cleans distant C",s.grid.is_clean("R1","C") and s.grid.is_clean("R1","B"))
	await idle(2)
	check("R1 objective complete",s.grid.room_terminal("R1")=="success" and s.combat.shots.is_empty(),where())
	if not await walk(Vector2(0,-6.5)) or not await walk(Vector2(0,-11)): return false
	if clean_first and not await pulse_at(Vector2(0,-11)): return false
	return await station(1)

func station(index: int) -> bool:
	var z := -11.0 if index==1 else -33.0
	var id := "H-0%d"%index
	var hp: int = s.combat.hp
	if not await walk(Vector2(-3,z)): return false
	var expected := mini(hp+1,5)
	check(id+" conditional pickup",s.combat.hp==expected and (s.grid.function_state(id)=="spent")== (hp<5),[hp,s.combat.hp,s.grid.function_state(id)])
	if not await walk(Vector2(0,z)) or not await walk(Vector2(-3,z)): return false
	check(id+" repeated visit has no extra heal",s.combat.hp==expected)
	return await walk(Vector2(0,z))

func r2(clean: String) -> bool:
	scenario = "R2 "+clean
	if not await walk(Vector2(0,-14.2)): return false
	check("R2 preparation permits R1 return window",s.card==&"R2" and flow.phase=="prepare",where())
	if not await walk(Vector2(0,-7.8)): return false
	check("R1 revisited without roster reactivation",s.card==&"R1" and live_count()==0,where())
	if not await wait_battle("R2"): return false
	var cells: int = s.grid.remaining("R2.A").size()+s.grid.remaining("R2.B").size()
	check("R2 I-29 + I-21",cells==50,cells)
	if clean=="both":
		if not await pulse_at(Vector2(0,-21.5)): return false
	elif clean=="partial":
		if not await pulse_at(Vector2(4,-21)): return false
	if not await resolve_enemies(): return false
	await idle(2)
	var clean_count := int(s.grid.is_clean("R2","A"))+int(s.grid.is_clean("R2","B"))
	check("R2 optional cleansing "+clean,s.grid.room_terminal("R2")=="success" and clean_count=={"zero":0,"partial":1,"both":2}[clean],clean_count)
	if not await walk(Vector2(0,-29.5)) or not await walk(Vector2(0,-33)): return false
	if not await pulse_at(Vector2(0,-33)) or not await station(2): return false
	if not await walk(Vector2(0,-34.7)): return false
	return link03_arrival()

func link03_arrival() -> bool:
	return check("real handoff without R3 or end game",s.card==&"LINK-03" and flow.phase=="boundary" and not flow.victory_locked and s.grid.room_terminal("R3")=="active",where())

func continue_game() -> bool:
	if not press_button("继续游戏"): return false
	observe_room()
	var slot_info: Dictionary = flow.slot_info()
	note("reopened",slot_info)
	return check("new process restores CP-01, story and teaching",s.card==&"STORY" and slot_info.state=="checkpoint" and s.grid.access_ready("P-01") and s.grid.story_complete() and flow.tutorial_completed() and s.combat.hp==5 and s.resources.energy==100,where())

func play() -> bool:
	if mode=="readback": return await continue_game()
	if not await teaching() or not await checkpoint() or not await transfer(): return false
	if mode=="branches":
		if not await kill_by_exposure() or not await transfer(): return false
		if not await r1(true) or not await wait_battle("R2"): return false
		if not await kill_by_exposure(): return false
		check("R2 death rewinds enemies, repairs, infection and gates",s.card==&"STORY" and s.grid.infected("R1.A") and s.grid.infected("LINK-02.H-01") and s.grid.room_terminal("R1")=="active" and s.grid.function_state("H-01")!="spent" and flow.tutorial_completed(),where())
		if not await transfer() or not await r1(false) or not await r2("partial"): return false
		key(KEY_ESCAPE)
		if not press_button("加载最近检查点") or not press_button("确认加载"): return false
		observe_room()
		check("manual restore rolls back spent H-02 and R2 enemies",s.grid.infected("LINK-03.H-02") and s.grid.function_state("H-02")!="spent" and s.grid.room_terminal("R2")=="active" and s.combat.shots.is_empty() and s.card==&"STORY",where())
		if not await transfer() or not await r1(false) or not await r2("both"): return false
		key(KEY_ESCAPE)
		if not press_button("新游戏") or not press_button("跳过已完成教学"): return false
		observe_room()
		check("skip starts required story before save",s.card==&"STORY" and flow.tutorial_completed() and not s.grid.story_complete() and not s.grid.access_ready("P-01") and flow.slot_info().state=="empty",where())
		return true
	return await r1(false) and await r2("zero")

func window_sampler_script() -> Script:
	return preload("res://tools/p4_b/window_sampler.gd")

func create_campaign() -> Node:
	var game: Node = load("res://scenes/game/campaign.tscn").instantiate()
	game.slot_directory = slot
	return game


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2:
		quit(2)
		return
	folder = args[0]
	slot = args[1]
	if args.size()>2: mode = args[2]
	var native := mode in ["window","screens"]
	if not native: journal = FileAccess.open(folder.path_join("trace.jsonl"),FileAccess.WRITE)
	await physics_frame
	campaign = create_campaign()
	root.add_child(campaign)
	s = campaign.session
	flow = campaign.flow
	ui = campaign.ui
	if native:
		sampler = window_sampler_script().new()
		root.add_child(sampler)
		sampler.start(campaign,folder,mode=="screens")
	s.lifecycle.connect(func(kind,owner,gen,seq,step,at):
		if owner!=s.get_instance_id(): check("lifecycle sender",false)
		note("lifecycle",[kind,"GameSession",gen,seq,step,at])
		if kind==&"session_ready": observe_room())
	flow.resolved.connect(func(kind,gen,at,detail): note("recovery",[kind,gen,at,detail]))
	record()
	check("60 Hz physics",Engine.physics_ticks_per_second==60)
	var ok := await play()
	check("selected route finished",ok,where())
	check("old room released and resource account closed",releases.all(func(pair): return pair[1] and pair[2]),releases)
	if mode not in ["readback"] and ok:
		for ability in ["dash","pulse","shot"]:
			check("real accepted input "+ability,abilities.get(ability,0)>0,abilities.get(ability,0))
		check("two homogeneous alternating N03 rings",rounds.get("T2.N03",{}).get(0,{}).values().all(func(x): return x[0]=="y") and rounds.get("T2.N03",{}).get(1,{}).values().all(func(x): return x[0]=="n") and rounds.get("T2.N03",{}).get(1,{}).size()==16,rounds.get("T2.N03",{}))
		check("T2 N01 actual Y delayed against ring",rounds.has("T2.N01") and rounds["T2.N01"][0][0][0]=="y" and absf(rounds["T2.N01"][0][0][1]-rounds["T2.N03"][0][0][1])>0.000001)
		check("real white cone interception and black body damage",hits.get("R2.N04-S/0",0)>0 and hits.get("R2.N04-S/1",0)>0,hits)
		if mode!="branches":
			for id in ["T1.N01","T2.N03","T2.N01","R1.N02","R1.Left","R1.Right","R2.N04","R2.Flank","R2.N04-S"]:
				var expected := 3 if id in ["T2.N03","R1.N02"] else 1
				check(id+" effective hit count",hits.get(id+"/1",0)==expected,hits.get(id+"/1",0))
	if sampler: sampler.finish()
	note("finish",[steps,where(),checks])
	campaign.free()
	if journal: journal.close()
	var result := FileAccess.open(folder.path_join("results.json"),FileAccess.WRITE)
	result.store_line(JSON.stringify(encode({"checks":checks,"failures":failures,"steps":steps,"display_frames":frames,"phases":phase_log,"combat":counts,"hits":hits,"rounds":rounds}),"  ",true,true))
	result.close()
	print("P4B ",mode," steps=",steps," failures=",failures)
	quit(int(not failures.is_empty()))
