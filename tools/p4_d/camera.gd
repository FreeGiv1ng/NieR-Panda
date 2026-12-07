extends "res://tools/p4_b_r01/camera_samples.gd"

# Sector coordinates. A completed upstream encounter is the only seeded
# outcome. Walking, dashing, re-framing, aiming and shots use the F5 flow.
const REST_APPROACH := ["R3",-46.0,-57.0,-67.0,-67.0,-50.0,-58.0]
const REPAIR_APPROACH := ["R4",0.0,-6.0,-12.75,-12.75,-2.0,-11.0]


func setup(leg: Array, name_: String, battle := false) -> void:
	tag = name_
	tick = 0
	stage = "init"
	shots.clear()
	pointer = POINTER
	var spec := Spec.new()
	spec.card = StringName(leg[0])
	var grid := World.new()
	for id in ["T1","T2","R1","R2","R3"]:
		grid.set_terminal(id,"success")
	grid.mark_story_complete()
	grid.mark_checkpoint("CP-01","active")
	if spec.card == &"R4":
		if not battle:
			grid.set_terminal("R4","success")
		grid.mark_checkpoint("CP-02","active")
	var start := spec.start_position() if battle else Vector3.ZERO
	assert(ses.replace_room(spec,317,grid,5,5,100.0,start,Area.create(spec)))
	flow = Flow.new(ses,folder.path_join("slot"))
	flow.phase = "prepare" if battle else "clear"
	if spec.card == &"R3":
		flow._sealed_entries = {"R2_ENTRY":true,"R3_ENTRY":true}
	flow._refresh_gates()
	ses.room.sync_space(grid,ses.logic_seconds)
	ses.set_physics_process(false)
	player = ses.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	await physics_frame
	var from := Vector3(0,0.5,float(leg[6])-float(ses.room.origin_z))
	var ray := PhysicsRayQueryParameters3D.create(from,from+Vector3.RIGHT*4.0,1,[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider.name != "WallBarrier":
		errs.append(tag+" missing static reference")
	reference = sector(hit.get("position",from))
	ses.combat.resolved.connect(func(e):
		if e.type=="shot": shots.append([e.id,e.kind,xyz(sector(e.position)),xyz(e.direction),e.speed]))
	await rest(15)


func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	ses.capacity_content_enabled = false
	root.add_child(ses)
	sink = FileAccess.open(folder.path_join("camera.jsonl"),FileAccess.WRITE)
	for leg: Array in [REST_APPROACH,REPAIR_APPROACH]:
		for reverse in [false,true]:
			for pattern in ["walk","dash","stop","reverse","aim"]:
				await traverse(leg,reverse,pattern)
	for pattern in ["walk","dash","stop","reverse","aim"]:
		await bay(REPAIR_APPROACH,pattern)
	await setup(REPAIR_APPROACH,"R4/battle/fixed",true)
	stage = "battle"
	for i in 180:
		await step(Vector2.LEFT if i<35 or i>=110 else Vector2.RIGHT,i in [110],true)
	ses.stop()
	ses.free()
	sink.close()
	var file := FileAccess.open(folder.path_join("errors.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(errs))
	print("P4-D camera fixtures ",errs)
	quit(int(not errs.is_empty()))
