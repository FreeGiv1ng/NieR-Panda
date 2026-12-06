extends "res://tools/p3_g/core_probe.gd"


func posed_shot(label: String, aim: Vector2) -> void:
	var eligible: float = session.logic_seconds
	var existing := session.combat.shots.keys()
	await tick(Vector2.ZERO,aim,false,false,true)
	var shot := {}
	for id in session.combat.shots:
		if id not in existing and session.combat.shots[id].kind == "player":
			shot = session.combat.shots[id]
	ck("new paid white "+label,not shot.is_empty())
	if shot.is_empty(): return
	var immediate: Vector3 = player.aim_direction
	var visual: Vector3 = -player.get_node("Model").global_transform.basis.z
	ck("shot uses immediate direction "+label,immediate.dot(shot.dir)>0.999)
	var camera: Camera3D = session.room.camera
	var native := camera.unproject_position(shot.pos)
	var crop := Rect2i(Vector2i(native)-Vector2i(42,42),Vector2i(84,84))
	var panda := body.get_node("PandaCore") as Node3D
	# The player stays visible in every frame, including the independent
	# no-Boss reference. Only the actual paid bullet and body are toggled.
	for mask in [7,6,2,3]:
		panda.visible = bool(mask&4)
		shot.view.visible = bool(mask&1)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		ck("native white frame "+label, img != null and img.get_size()==Vector2i(1920,1080))
		if img == null: return
		ck("white crop stored",img.get_region(crop).save_png(out.path_join("%s-%d.png" % [label,mask]))==OK)
		if mask == 7:
			ck("full scene stored",img.save_png(out.path_join(label+"-scene.png"))==OK)
	panda.visible = true
	shot.view.visible = true
	frames.append({"key":label,"time":eligible,"origin":shot.origin,"position":shot.pos,
		"direction":shot.dir,"aim":immediate,"model_forward":visual,"crop":crop})


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.msaa_3d = Viewport.MSAA_4X
	trace = FileAccess.open(out.path_join("trace.jsonl"),FileAccess.WRITE)
	root.add_child(session)
	radius = 1.50
	trial = "white at front contact"
	await restart(C)
	await walk(C+Vector2.DOWN*2.4)
	for i in 30: await tick(Vector2.UP,C)
	await posed_shot("towards",C)
	for i in 11: await tick(Vector2.ZERO,C)
	# Change 180 degrees on the exact second firing step.
	await posed_shot("outwards",C+Vector2.DOWN*8)
	trace.close()
	session.free()
	var f := FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failed":failures,"frames":frames},"\t",true,true))
	f.close()
	print("CORE_FIRE checks=",checks.size()," failures=",failures)
	quit(int(failures>0))
