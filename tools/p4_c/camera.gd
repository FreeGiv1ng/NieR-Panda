extends "res://tools/p4_b_r01/camera_samples.gd"

# Independent M-to-L approach fixtures. The inherited sampler records the
# real physics transform, pointer projection, inputs, gates and projectile IDs.
const APPROACH := ["R2",-22.0,-31.0,-36.3,-37.7,-22.0,-33.0]
var sight: FileAccess
var geometry := {}


func camera_ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,1,[player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(query)


func capture(move: Vector2, dash: bool, shoot: bool, pre_dir: Vector3) -> void:
	super.capture(move,dash,shoot,pre_dir)
	if ses.card != &"R3" or flow.phase != "battle":
		return
	var camera: Camera3D = ses.room.camera
	var actors := {}
	for key in ses.deployment.actors:
		var actor = ses.deployment.actors[key]
		if not actor.live(): continue
		var center: Vector3 = actor.position + Vector3.UP*0.5
		var blocker := camera_ray(camera.global_position,center)
		var lower := Vector2.INF
		var upper := -Vector2.INF
		for mesh: MeshInstance3D in actor.view._meshes:
			var bounds: AABB = mesh.get_aabb()
			for i in 8:
				var px := camera.unproject_position(mesh.global_transform*bounds.get_endpoint(i))
				lower = lower.min(px)
				upper = upper.max(px)
		actors[key] = {"center_px":xy(camera.unproject_position(center)),
			"model_box_px":[xy(lower),xy(upper)],
			"wall":str(blocker.collider.name) if not blocker.is_empty() else "",
			"facing":xyz(-actor.transform.basis.z),"born":actor.born,
			"fire_due":actor.next_fire if is_finite(actor.next_fire) else null}
	var projectiles := []
	for id in ses.combat.shots:
		var shot: Dictionary = ses.combat.shots[id]
		if shot.faction == "enemy":
			projectiles.append([id,shot.source_key,shot.kind,shot.born,xyz(shot.pos),
				xy(camera.unproject_position(shot.pos)),
				camera_ray(camera.global_position,shot.pos).is_empty()])
	sight.store_line(JSON.stringify({"case":tag,"tick":tick,"time":ses.logic_seconds,
		"actors":actors,"shots":projectiles,"source_px":xy(camera.unproject_position(Vector3(0,0.5,-5))),
		"spread_due":ses.mission.next_spread if is_finite(ses.mission.next_spread) else null},"",true,true))


func reach_battle(dash: bool) -> void:
	pointer = POINTER
	stage = "travel"
	for i in 220:
		if flow.phase == "battle" and ses.card == &"R3": break
		await step(Vector2.UP,dash and i%13 == 0)
	if ses.card != &"R3" or flow.phase != "battle":
		errs.append(tag+" did not enter R3")
		return
	stage = "arrived"
	await rest(145)


func edge_clear(pattern: String) -> void:
	await setup(APPROACH,"R2/edge/"+pattern,true)
	stage = "edge_fight"
	await step()
	# Shoot the turning shield first, from its exposed side at deployment.
	# The remaining pursuers close on the stationary CLEANER at the north door.
	for id in ["R2.N04-S","R2.N04","R2.Flank"]:
		if pattern == "moving_walk" and id == "R2.Flank":
			break
		for i in 270:
			var target: Dictionary = ses.combat.targets[id]
			if target.hp <= 0: break
			pointer = ses.room.camera.unproject_position(target.point)
			await step(Vector2.ZERO,false,true)
			if ses.combat.failed: break
		if ses.combat.targets[id].hp > 0:
			errs.append(tag+" could not clear "+id)
			return
	if pattern == "moving_walk":
		# Run back towards the door at the full ordinary speed while the
		# last shot is in flight. Only the real hit can open the exit.
		stage = "run_up"
		await toward(-24.0,1,"walk",0)
		await rest(14)
		stage = "moving_hit"
		var fired := false
		for i in 130:
			if flow.phase == "clear": break
			pointer = ses.room.camera.unproject_position(ses.combat.targets["R2.Flank"].point)
			var trigger: bool = not fired and player.position.z <= -7.45
			await step(Vector2.UP,false,trigger)
			fired = fired or trigger
	if flow.phase != "clear":
		errs.append(tag+" missing clear")
		return
	await reach_battle(pattern=="dash")


func measure_geometry() -> void:
	# Ray endpoints are in local R3 coordinates. Open and close the actual
	# physical door shapes to distinguish room edges from passage ends.
	var room = ses.room
	var scans := [
		["west",Vector3(0,0.5,-1),Vector3(-18,0.5,-1)],
		["east",Vector3(0,0.5,-1),Vector3(18,0.5,-1)],
		["north",Vector3(4,0.5,0),Vector3(4,0.5,-18)],
		["south",Vector3(4,0.5,0),Vector3(4,0.5,18)],
		["outer_west",Vector3(-18,0.5,-1),Vector3(0,0.5,-1)],
		["outer_east",Vector3(18,0.5,-1),Vector3(0,0.5,-1)],
		["outer_north",Vector3(4,0.5,-18),Vector3(4,0.5,0)],
		["outer_south",Vector3(4,0.5,12),Vector3(4,0.5,0)],
		["entry_door",Vector3(0,0.5,0),Vector3(0,0.5,17)],
		["exit_door",Vector3(0,0.5,0),Vector3(0,0.5,-17)],
		["exit_left",Vector3(0,0.5,-12),Vector3(-8,0.5,-12)],
		["exit_right",Vector3(0,0.5,-12),Vector3(8,0.5,-12)],
		["boundary",Vector3(0,0.5,-12),Vector3(0,0.5,-20)]]
	room.set_gates({"R3_ENTRY":true,"R3":true})
	await physics_frame
	for scan in scans:
		var hit := camera_ray(scan[1],scan[2])
		if hit.is_empty():
			errs.append("missing "+scan[0])
			continue
		geometry[scan[0]] = {"sector":xyz(sector(hit.position)),"local":xyz(hit.position),
			"collider":str(hit.collider.name)}
	var file := FileAccess.open(folder.path_join("geometry.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(geometry,"  ",true,true))


func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	root.add_child(ses)
	sink = FileAccess.open(folder.path_join("camera.jsonl"),FileAccess.WRITE)
	sight = FileAccess.open(folder.path_join("visibility.jsonl"),FileAccess.WRITE)
	for reverse in [true,false]:
		for pattern in ["walk","dash","stop","reverse","aim"]:
			await traverse(APPROACH,reverse,pattern)
	for pattern in ["walk","moving_walk","dash"]:
		await edge_clear(pattern)
	if ses.card == &"R3":
		await measure_geometry()
	ses.stop()
	ses.free()
	sink.close()
	sight.close()
	var file := FileAccess.open(folder.path_join("errors.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(errs))
	print("M -> L camera checks ",errs)
	quit(int(not errs.is_empty()))
