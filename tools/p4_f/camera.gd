extends "res://tools/p4_b_r01/camera_samples.gd"

## Upstream success and earlier checkpoints are fixture initial conditions.
## Walk, return, dash, aim, choose skip, reframe and deploy on the campaign flow.
const APPROACH := ["R5",-22.0,-32.0,-35.2,-37.2,-23.0,-32.0]
var sight: FileAccess


func capture(move: Vector2, dash: bool, shoot: bool, pre_dir: Vector3) -> void:
	super.capture(move,dash,shoot,pre_dir)
	if ses.card != &"R6" or flow.phase!="battle":
		return
	var cam: Camera3D = ses.room.camera
	var actors := {}
	for key in ses.deployment.actors:
		var actor = ses.deployment.actors[key]
		if not actor.live():
			continue
		var center: Vector3 = actor.position + Vector3.UP*0.5
		var lower := Vector2.INF
		var upper := -Vector2.INF
		for mesh: MeshInstance3D in actor.view._meshes:
			var box := mesh.get_aabb()
			for i in 8:
				var px := cam.unproject_position(mesh.global_transform*box.get_endpoint(i))
				lower = lower.min(px)
				upper = upper.max(px)
		var ray := PhysicsRayQueryParameters3D.create(cam.global_position,center,1,[player.get_rid()])
		actors[key] = {"center":xy(cam.unproject_position(center)),"box":[xy(lower),xy(upper)],
			"clear_ray":player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()}
	var visible_shots := []
	for id in ses.combat.shots:
		var shot: Dictionary = ses.combat.shots[id]
		if shot.faction == "enemy":
			var ray := PhysicsRayQueryParameters3D.create(cam.global_position,shot.pos,1,[player.get_rid()])
			visible_shots.append([id,shot.source_key,shot.kind,shot.born,xy(cam.unproject_position(shot.pos)),
				player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()])
	sight.store_line(JSON.stringify({"case":tag,"tick":tick,"actors":actors,"shots":visible_shots},"",true,true))


func setup(leg: Array, name_: String, late := false) -> void:
	tag = name_
	tick = 0
	shots.clear()
	pointer = POINTER
	stage = "init"
	var spec := Spec.new()
	spec.card = &"R5"
	var grid := World.new()
	grid.mark_story_complete()
	for id in ["CP-01","CP-02"]:
		grid.mark_checkpoint(id,"active")
	grid.set_terminal("R4","success")
	grid.set_terminal("R5","success")
	if not name_.begins_with("undecided") and not late:
		grid.mark_checkpoint("CP-03","skipped")
	var at := Vector3(0,0,-8.3) if late else Vector3.ZERO
	assert(ses.replace_room(spec,317,grid,5,5,100.0,at,Area.create(spec)))
	ses.set_physics_process(false)
	flow = Flow.new(ses,folder.path_join("slot"))
	flow.phase = "clear"
	flow._sealed_entries.R5_ENTRY = true
	flow._refresh_gates()
	ses.room.sync_space(grid,0)
	player = ses.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	ses.combat.resolved.connect(func(e):
		if e.type=="shot":
			shots.append([e.id,e.kind,xyz(sector(e.position)),xyz(e.direction),e.speed]))
	await physics_frame
	var from := Vector3(0,0.5,float(leg[6])-float(ses.room.origin_z))
	var query := PhysicsRayQueryParameters3D.create(from,from+Vector3.RIGHT*4,1,[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider.name != "WallBarrier":
		errs.append(tag+" missing reference wall")
	reference = sector(hit.get("position",from))
	if not late:
		await rest(15)


func undecided() -> void:
	await setup(APPROACH,"undecided/dash/cancel/skip/return")
	stage = "undecided"
	for i in 100:
		await step(Vector2.UP, i in [25,45,65])
	if ses.card != &"LINK-05" or flow.phase != "passage" or not flow.closed_gates.R6_ENTRY:
		errs.append("undecided crossed R6")
	var first := flow.preview()
	flow.cancel()
	ses.set_physics_process(false)
	if first.get("id")!="CP-03" or ses.grid.function_state("CP-03")!="ready":
		errs.append("cancel changed CP-03")
	stage = "return_before_decision"
	await toward(-29.5,1,"walk",-31)
	if ses.card != &"R5" or ses.mission.guard_running() or ses.deployment != null:
		errs.append("R5 return before decision")
	await toward(-32.0,-1,"walk",-31)
	if flow.preview().get("id")!="CP-03" or not flow.skip():
		errs.append("skip")
	ses.set_physics_process(false)
	stage = "prepare"
	await toward(-35.1,-1,"walk",-33)
	if ses.card!=&"R6" or flow.phase!="prepare":
		errs.append("R6 preparation")
	stage = "return_after_decision"
	await toward(-29.5,1,"walk",-32)
	if ses.card != &"R5" or ses.mission.guard_running() or ses.deployment != null:
		errs.append("R5 return after decision")
	stage = "enter"
	await toward(-37.0,-1,"walk",-35)
	if flow.phase!="battle" or not flow.closed_gates.R6_ENTRY:
		errs.append("R6 activation")


func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	root.add_child(ses)
	sink = FileAccess.open(folder.path_join("camera.jsonl"),FileAccess.WRITE)
	sight = FileAccess.open(folder.path_join("visibility.jsonl"),FileAccess.WRITE)
	for returning in [false,true]:
		for pattern in ["walk","dash","stop","reverse","aim"]:
			await traverse(APPROACH,returning,pattern)
	await undecided()
	await setup(APPROACH,"at_exit/chained_dash",true)
	stage = "travel"
	for i in 100:
		await step(Vector2.UP,i%13==0)
		if flow.can_checkpoint()=="CP-03":
			if flow.preview().get("id")!="CP-03" or not flow.skip():
				errs.append("late exit CP-03 decision")
			ses.set_physics_process(false)
		if flow.phase=="battle":
			break
	if flow.phase!="battle":
		errs.append("late exit did not reach battle")
	stage = "arrived"
	await rest(145)
	sink.close()
	sight.close()
	ses.free()
	var f := FileAccess.open(folder.path_join("camera-errors.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify(errs))
	print("P4-F M to L camera errors ",errs)
	quit(int(not errs.is_empty()))
