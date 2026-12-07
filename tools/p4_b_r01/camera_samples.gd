extends SceneTree

# Each test seeds a cleared upstream ledger. All following motion, entries,
# gates, deployments, aim updates and paid shots use the production objects.
const Session := preload("res://scripts/core/game_session.gd")
const Flow := preload("res://scripts/levels/p4_b_flow.gd")
const Area := preload("res://scripts/levels/p4_b_space.gd")
const World := preload("res://scripts/world/infection_world.gd")
const Spec := preload("res://scripts/recovery/recovery_space.gd")
const DT := 1.0/60.0
const POINTER := Vector2(1170,490)
# upstream, start sector Z, centre, furthest legal turnaround before sealing,
# destination for a one-way run, return end, static reference sector Z.
const LEGS := [
	["T1",0.0,-8.5,-11.4,-13.1,-2.0,-8.0],
	["T2",-17.0,-25.5,-32.9,-33.0,-18.0,-25.0],
	["R1",0.0,-11.0,-14.2,-16.3,-2.0,-11.0],
	["R2",-22.0,-32.1,-34.7,-34.7,-23.0,-33.0]]
var ses := Session.new()
var flow: Flow
var player
var tag := ""
var stage := ""
var reference: Vector3
var sink: FileAccess
var tick := 0
var shots := []
var errs := []
var folder: String
var pointer := POINTER

func _initialize() -> void:
	run.call_deferred()

func xyz(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

func xy(p: Vector2) -> Array:
	return [p.x,p.y]

func sector(p: Vector3) -> Vector3:
	return p + Vector3.BACK * float(ses.room.origin_z)

func capture(move: Vector2, dash: bool, shoot: bool, pre_dir: Vector3) -> void:
	var camera: Camera3D = ses.room.camera
	var pose := sector(camera.global_position)
	var base: Vector3 = ses.room._camera_base
	var zoom := pose.y/base.y
	var screen := camera.unproject_position(reference - Vector3.BACK * float(ses.room.origin_z))
	var actual: Vector3 = player.aim_point
	var residual: float = camera.unproject_position(actual).distance_to(pointer) if player.pointer_valid else -1
	var gates := {}
	for id: String in ses.room._closed:
		gates[id] = not ses.room.get_node("GateBarrier/"+id).disabled
	var live_screen := {}
	for id: String in ses.combat.targets:
		var target: Dictionary = ses.combat.targets[id]
		if target.hp > 0:
			live_screen[id] = xy(camera.unproject_position(target.point))
	var row := {"case":tag,"tick":tick,"stage":stage,"time":ses.logic_seconds,
		"input":[xy(move),dash,shoot,xy(pointer)],"card":ses.card,"phase":flow.phase,
		"mission":ses.mission.status,"gates":gates,"deployed":ses.deployment!=null,"enemy_px":live_screen,
		"player":xyz(sector(player.global_position)),"local":xyz(player.position),
		"velocity":xyz(player.velocity),"dash_until":player.dash_until,
		"player_px":xy(camera.unproject_position(player.global_position)),"camera":xyz(pose),"focus_z":pose.z-base.z*zoom,"depth":zoom*21-4,
		"rotation":xyz(camera.rotation_degrees),"fov":camera.fov,
		"reference":xyz(reference),"reference_px":xy(screen),
		"pointer_valid":player.pointer_valid,"aim":xyz(sector(actual)),
		"aim_direction":xyz(player.aim_direction),"pre_shot_direction":xyz(pre_dir),
		"reprojection_px":residual,"shot_events":shots.duplicate()}
	sink.store_line(JSON.stringify(row,"",true,true))
	shots.clear()

func step(move := Vector2.ZERO, dash := false, shoot := false) -> void:
	await physics_frame
	player.set_replay_input(move,pointer,true,shoot,dash,false)
	var pre_dir: Vector3 = player.aim_direction
	ses._physics_process(DT)
	flow.advance(DT)
	tick += 1
	capture(move,dash,shoot,pre_dir)

func rest(n: int) -> void:
	for i in n:
		await step()


func toward(z: float, dir: int, pattern: String, middle: float) -> void:
	var acted := false
	for i in 260:
		if (sector(player.position).z-z)*dir >= 0:
			return
		var move := Vector2(0,dir)
		var distance := absf(sector(player.position).z-middle)
		var trigger := distance < 2.9 and not acted
		if pattern in ["stop","reverse"] and distance < 0.55 and not acted:
			acted = true
			var saved := stage
			stage = pattern
			if pattern=="stop":
				await rest(100)
			else:
				for j in 20: await step(-move)
			stage = saved
		var dash := pattern=="dash" and (trigger or (acted and i%22==0))
		acted = acted or dash
		await step(move,dash,pattern=="aim")
		if flow.phase=="story":
			var saved_stage := stage
			stage = "story_locked"
			await rest(65)
			stage = saved_stage
			flow.interact()
			ses.set_physics_process(false)
	errs.append(tag+" did not reach "+str(z))

func setup(leg: Array, name_: String, late_clear := false) -> void:
	tag = name_
	pointer = POINTER
	tick = 0
	shots.clear()
	stage = "init"
	var spec := Spec.new()
	spec.card = StringName(leg[0])
	var grid := World.new()
	if not late_clear:
		grid.set_terminal(leg[0],"success")
	elif spec.card == &"R1":
		grid.pulse("R1",Vector3(-5,0,-3))
		grid.pulse("R1",Vector3(5,0,-3))
	if spec.card == &"T2": grid.set_terminal("T1","success")
	if spec.card == &"R2": grid.set_terminal("R1","success")
	var at := Vector3(0,0,float(leg[1])-float(World.Config.FRAMES[leg[0]][1]))
	if late_clear:
		at.z = -6.0 if spec.card == &"T1" else -8.0
	ses.replace_room(spec,317,grid,5,5,100.0,at,Area.create(spec))
	flow = Flow.new(ses,folder.path_join("slot"))
	flow.phase = "prepare" if late_clear else "clear"
	flow._tutorial_recorded = true
	if spec.card == &"T2": flow._sealed_entries.T2_ENTRY = true
	if spec.card == &"R2": flow._sealed_entries.R2_ENTRY = true
	flow._refresh_gates()
	ses.room.sync_space(grid,ses.logic_seconds)
	ses.set_physics_process(false)
	player = ses.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	await physics_frame
	var from := Vector3(0,0.5,float(leg[6])-float(ses.room.origin_z))
	var query := PhysicsRayQueryParameters3D.create(from,from+Vector3.RIGHT*4.0,1,[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider.name!="WallBarrier":
		errs.append(tag+" missing static reference wall")
	reference = sector(hit.get("position",from))
	ses.combat.resolved.connect(func(e):
		if e.type=="shot":
			shots.append([e.id,e.kind,xyz(sector(e.position)),xyz(e.direction),e.speed]))
	await physics_frame
	if not late_clear:
		await rest(70)

func traverse(leg: Array, reverse: bool, pattern: String) -> void:
	await setup(leg,"%s/%s/%s"%[leg[0],"return" if reverse else "out",pattern])
	if reverse:
		stage = "approach"
		await toward(leg[3],-1,"walk",leg[2])
		stage = "turnaround"
		await rest(65)
	stage = "travel"
	await toward(leg[5] if reverse else leg[4],1 if reverse else -1,pattern,leg[2])
	stage = "arrived"
	await rest(85)
	if reverse:
		stage = "return_center"
		await toward(leg[1],1,"walk",leg[2])
		stage = "center_settled"
		await rest(70)

func bay(leg: Array, pattern: String) -> void:
	await setup(leg,"%s/bay/%s"%[leg[0],pattern])
	stage = "approach"
	await toward(leg[6],-1,"walk",leg[2])
	stage = "turnaround"
	await rest(65)
	for direction in [-1,1]:
		stage = "bay_in" if direction<0 else "bay_out"
		var destination := -3.0 if direction<0 else 0.0
		for i in 90:
			if (player.position.x-destination)*direction>=0: break
			var move := Vector2(direction,0)
			if i==11 and pattern=="stop":
				stage = "stop"
				await rest(60)
				stage = "bay_in" if direction<0 else "bay_out"
			if i==11 and pattern=="reverse":
				stage = "reverse"
				for j in 10: await step(-move)
				stage = "bay_in" if direction<0 else "bay_out"
			await step(move,pattern=="dash" and i==4,pattern=="aim")
		stage = "arrived"
		await rest(75)

func last_hit_at_exit(leg: Array, dash: bool) -> void:
	await setup(leg, leg[0]+("/exit/chained_dash" if dash else "/exit/walk"),true)
	stage = "battle_at_exit"
	await step()
	for i in 260:
		if flow.phase=="clear":
			break
		for id: String in ses.combat.targets:
			var target: Dictionary = ses.combat.targets[id]
			if target.hp>0:
				pointer = ses.room.camera.unproject_position(target.point)
				break
		await step(Vector2.ZERO,false,true)
	if flow.phase!="clear":
		errs.append(tag+" upstream enemies not cleared")
		return
	pointer = POINTER
	stage = "travel"
	for i in 130:
		if flow.phase=="battle": break
		await step(Vector2.UP,dash and i%13==0)
	if flow.phase!="battle": errs.append(tag+" destination not activated")
	stage = "arrived"
	await rest(80)

func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920,1080)
	root.content_scale_size = Vector2i(1920,1080)
	root.add_child(ses)
	if root.get_visible_rect().size != Vector2(1920,1080):
		errs.append("viewport size differs from 1920x1080")
	sink = FileAccess.open(folder.path_join("camera.jsonl"),FileAccess.WRITE)
	for leg: Array in LEGS:
		if leg[0] in ["T1","R1"]:
			await last_hit_at_exit(leg,false)
			await last_hit_at_exit(leg,true)
		for reverse in [false,true]:
			for pattern in ["walk","dash","stop","reverse","aim"]:
				await traverse(leg,reverse,pattern)
		if leg[0] in ["R1","R2"]:
			for pattern in ["walk","dash","stop","reverse","aim"]:
				await bay(leg,pattern)
	ses.stop()
	ses.free()
	sink.close()
	print("Camera fixture errors ",errs)
	quit(int(not errs.is_empty()))
