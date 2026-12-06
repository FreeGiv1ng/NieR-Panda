extends SceneTree

const Scene := preload("res://scenes/visual_tests/p2_e/composition/inspection.tscn")
const PICKS := {"T1":0.83,"T2":2.05,"R1":0.56,"R2":1.6,"R3":1.70,"R4":1.09,
	"R5":2.53,"R6":1.09,"B":3.78,"H":2.20,"CP03":2.98,"REST":1.65,"CORE":0.22,"STORY":2.18}
const EXTRAS := {"B":[0.3,1.1,1.82,2.85,3.37,3.78,4.91],
	"R5":[0.35,1.68,2.53,3.51,4.92],"R3":[0.92,1.70,2.57,4.08],"R6":[1.09,2.18,3.04],"R4":[1.09,2.18,3.04]}
var viewer
var output: String
var errors := []
var report := {"frames":{}, "pairs":{}, "clips":{}, "priority":{}}

func _initialize() -> void:
	run.call_deferred()

func draw() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return viewer.stage.get_texture().get_image()

func frame(label: String, clip := false) -> void:
	var img := await draw()
	var path := output.path_join(label)
	var code := img.save_jpg(path + ".jpg", 0.98) if clip else img.save_png(path + ".png")
	if img.get_size() != Vector2i(1920,1080) or code != OK:
		errors.append(label)

func xyz(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

func sample_record(node: Node3D) -> Dictionary:
	var p := node.global_position
	var px: Vector2 = viewer.room.camera.unproject_position(p)
	return {"xyz":xyz(p),"px":[px.x,px.y],"visible":node.is_visible_in_tree()}

func save_still(key: String, label: String, t: float) -> void:
	viewer.sample_at(t)
	await frame(label)
	var actors := {}
	var zones := {}
	for id in viewer.space.actors:
		actors[id] = sample_record(viewer.space.actors[id])
	for id in viewer.space.regions:
		zones[id] = sample_record(viewer.space.regions[id])
	var cam: Camera3D = viewer.room.camera
	report.frames[label] = {"room":key,"t":t,"cue":viewer.cue_titles[viewer.cue],
		"camera":xyz(cam.position),"pitch":cam.rotation_degrees.x,"fov":cam.fov,"actors":actors,"zones":zones}

func pairs(key: String) -> void:
	viewer.select_room(key)
	viewer.sample_at(0.18)
	for idx in 3:
		viewer.set_probe(idx)
		var d: Dictionary = viewer.probes.get_record()
		var node: Node3D = viewer.probes.target_node
		var label := "%s-probe%d" % [key,idx]
		d["t"] = viewer.clip_time
		d["px"] = sample_record(node).px
		d["camera"] = xyz(viewer.room.camera.position)
		await frame(label + "-on")
		viewer.set_target_shown(false)
		await frame(label + "-off")
		viewer.set_target_shown(true)
		report.pairs[label] = d
		if key == "R3" and idx == 2:
			var orb: Node3D = viewer.probes.samples.DarkSphere
			var name := "R3-black-sphere"
			await frame(name + "-on")
			orb.hide()
			await frame(name + "-off")
			orb.show()
			report.pairs[name] = {"t":viewer.clip_time,"px":sample_record(orb).px,
				"xyz":xyz(orb.global_position),"target":"DarkSphere","placement":"artificial",
				"description":"R3 普通感染上的人工黑球","camera":xyz(viewer.room.camera.position)}

func priorities(key: String) -> void:
	viewer.select_room(key)
	for i in viewer.cue_times.size():
		var t := minf(viewer.duration-0.01,float(viewer.cue_times[i])+0.12)
		viewer.sample_at(t)
		var tag := "%s-priority%02d" % [key,i]
		await frame(tag+"-all")
		viewer.low_detail = false
		viewer.pollution = false
		viewer.apply_layers()
		await frame(tag+"-reduced")
		viewer.low_detail = true
		viewer.pollution = true
		viewer.apply_layers()
		report.priority[tag] = {"room":key,"t":t,"cue":viewer.cue_titles[viewer.cue]}

func movie(key: String) -> void:
	viewer.select_room(key)
	DirAccess.make_dir_recursive_absolute(output.path_join(key))
	var count := roundi(viewer.duration * 60)
	for i in count:
		viewer.sample_at(i/60.0)
		await frame("%s/%04d" % [key,i],true)
	report.clips[key] = {"frames":count,"seconds":count/60.0,"cue_times":viewer.cue_times,"cue_titles":viewer.cue_titles}

func source_overlap() -> void:
	viewer.select_room("R3")
	viewer.sample_at(4.08)
	var record := sample_record(viewer.space.regions["S"])
	await frame("R3-source-stood")
	viewer.set_target_shown(false)
	await frame("R3-source-alone")
	viewer.set_target_shown(true)
	record["t"] = viewer.clip_time
	record["camera"] = xyz(viewer.room.camera.position)
	record["player"] = xyz(viewer.space.cleaner.global_position)
	report["source_overlap"] = record

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].is_absolute_path() or DisplayServer.get_name()=="headless":
		push_error("Use Vulkan with -- <absolute capture directory> stills|clips|preview")
		quit(1)
		return
	output = args[0]
	var mode := args[1]
	DirAccess.make_dir_recursive_absolute(output)
	viewer = Scene.instantiate()
	root.add_child(viewer)
	await process_frame
	report["renderer"] = RenderingServer.get_current_rendering_method()
	report["device"] = RenderingServer.get_video_adapter_name()
	report["engine"] = Engine.get_version_info().string
	report["msaa_3d"] = viewer.stage.msaa_3d
	if mode in ["stills","preview"]:
		for key: String in viewer.Cards.KEYS:
			viewer.select_room(key)
			await save_still(key,key,PICKS[key])
			if mode == "stills":
				await save_still(key,key+"-start",0.0)
				for i in viewer.cue_times.size():
					var t := minf(viewer.duration-0.01, float(viewer.cue_times[i])+0.12)
					await save_still(key,"%s-cue%02d"%[key,i],t)
				for i in EXTRAS.get(key,[]).size():
					await save_still(key,"%s-extra%02d"%[key,i],EXTRAS[key][i])
		if mode == "stills":
			await source_overlap()
			for key in ["T1","R1","R3","R5","B","H","CP03","REST","CORE"]:
				await pairs(key)
			for key in ["R3","R5"]:
				await priorities(key)
			viewer.select_room("R6")
			viewer.sample_at(1.18)
			viewer.get_node("Stage/Envelopes").show()
			viewer.get_node("Stage/Envelopes").queue_redraw()
			await draw()
			if root.get_texture().get_image().save_png(output.path_join("controls.png")) != OK:
				errors.append("controls")
	elif mode == "clips":
		for key in ["R3","R5","R6","B"]:
			await movie(key)
	elif mode == "source":
		await source_overlap()
	else:
		errors.append("unknown mode")
	report["errors"] = errors
	var file := FileAccess.open(output.path_join(mode+".json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(report,"  "))
	file.close()
	viewer.free()
	await process_frame
	quit(int(not errors.is_empty()))

