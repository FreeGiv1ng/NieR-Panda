extends "res://tools/p4_b_r01/camera_samples.gd"

# One additional contact-time probe. The final real projectile travels while
# the player is already walking north at full ordinary speed.
func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920,1080)
	root.content_scale_size = Vector2i(1920,1080)
	root.add_child(ses)
	sink = FileAccess.open(folder.path_join("camera.jsonl"),FileAccess.WRITE)
	await setup(LEGS[2],"R1/exit/moving_last_hit",true)
	stage = "battle"
	await step()
	await toward(-2.5,1,"walk",0)
	await rest(20)
	for key: String in ["R1.N02","R1.Left"]:
		for i in 230:
			if ses.combat.targets[key].hp==0: break
			pointer = ses.room.camera.unproject_position(ses.combat.targets[key].point)
			await step(Vector2.ZERO,false,true)
	if ses.combat.targets["R1.Right"].hp!=1: errs.append("last enemy missing")
	await rest(5)
	var last_events := []
	ses.combat.resolved.connect(func(e):
		if e.type in ["target_hit","target_death"]:
			last_events.append({"type":e.type,"target":e.target,"at":e.time,"shot":e.get("id"),
				"part":e.get("part"),"hp":e.get("hp"),"amount":e.get("amount")}))
	stage = "moving_last_hit"
	var fired := false
	for i in 200:
		pointer = ses.room.camera.unproject_position(ses.combat.targets["R1.Right"].point)
		var trigger: bool = player.position.z <= -5.22 and not fired
		await step(Vector2.UP,false,trigger)
		fired = fired or trigger
		if flow.phase=="clear": break
	if flow.phase!="clear": errs.append("final projectile did not clear the mission")
	stage = "travel"
	pointer = POINTER
	for i in 100:
		if flow.phase=="battle": break
		await step(Vector2.UP)
	if flow.phase!="battle" or ses.card!=&"R2": errs.append("continuous walk missed R2 activation")
	stage = "arrived"
	await rest(70)
	ses.stop()
	ses.free()
	sink.close()
	var receipt := FileAccess.open(folder.path_join("last_hit.json"),FileAccess.WRITE)
	receipt.store_line(JSON.stringify(last_events,"",true,true))
	receipt.close()
	print("Moving last-hit fixture errors ",errs)
	quit(int(not errs.is_empty()))
