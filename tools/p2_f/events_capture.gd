extends SceneTree

const Viewer := preload("res://scenes/visual_tests/p2_f/concurrency.tscn")
const PLAN := {
	"R6":[0.58,0.72,0.82,1.16,1.80,2.93],
	"R3":[1.68,2.64,3.82,4.12,4.94],
	"R4":[0.83,1.17,1.81,2.94],
	"R5":[0.10,0.52,1.69,2.54,3.48,4.33,4.93],
	"H":[1.44,2.15,3.67],
	"CP03":[1.50,2.21,3.72]
}
var v
var output: String
var report := {"checks":{},"frames":{},"clips":{}}
var failed := []

func _initialize() -> void:
	run.call_deferred()

func check(tag: String, ok: bool) -> void:
	report.checks[tag] = ok
	if not ok:
		failed.append(tag)

func xyz(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

func locate(node: Node3D) -> Dictionary:
	var pos := node.global_position
	var px: Vector2 = v.room.camera.unproject_position(pos + Vector3.UP * 0.25)
	return {"world":xyz(pos),"pixel":[px.x,px.y],"visible":node.is_visible_in_tree()}

func state() -> Dictionary:
	var rec := {"room":v.key,"t":v.clip_time,"cue":v.cue_titles[v.cue],
		"camera":xyz(v.room.camera.position),"fov":v.room.camera.fov,"actors":{},"zones":{},"shots":[]}
	for id in v.space.actors:
		var actor: Node3D = v.space.actors[id]
		rec.actors[id] = locate(actor)
		if id in ["H-01","CP-03","Guardian"]:
			rec.actors[id].state = actor.state
	for id in v.space.regions:
		var zone = v.space.regions[id]
		rec.zones[id] = locate(zone)
		rec.zones[id].infected = zone.anchor_infected
		rec.zones[id].cells = zone.current_cells.size()
	if v.events != null:
		for track in v.events.flights.tracks:
			if track.actor.visible:
				rec.shots.append([track.kind,xyz(track.actor.position),xyz(track.actor.rotation)])
	match v.key:
		"R6","R4":
			var pair = v.events.relation
			rec["protection"] = {"target":str(pair.protected_target.name),"linked":pair.linked,"white_grid":pair.shell.visible,"source":str(pair.source.name),"packet":pair.clouds.has("connection"),"spawn":pair.spawn_state,"bracket":pair.actors.bracket.visible}
			if v.key == "R6":
				rec["dash"] = {"core":v.dash.core.visible,"craft":locate(v.dash.craft),"state":v.dash.state,"trail_count":v.dash.streams.size()}
				rec["death"] = {"actors":v.death.enemy_alive.duplicate(),"clouds":v.death.clouds.size()}
		"R5":
			rec["guard"] = {"integrity":v.events.guard_level,"state":v.events.guard_state,"supply":v.events.supply.active,"local_marker":v.events.supply.receiver.visible}
		"R3":
			rec["network"] = {"last":v.events.last_event.duplicate(true),"ground_packets":[]}
			for lane in v.events.marks.lanes:
				for part in lane.get_children():
					if part.is_visible_in_tree():
						rec.network.ground_packets.append(xyz(part.global_position))
	return rec

func expected(rec: Dictionary) -> void:
	var t: float = rec.t
	var name := "%s-%.2f-" % [v.key,t]
	match v.key:
		"R4","R6":
			var p: Dictionary = rec.protection
			check(name+"target_and_grid", p.target == ("N01" if v.key=="R4" else "S-V01") and p.linked == (t < 2.80) and p.white_grid == p.linked)
			check(name+"packet",p.packet == (fposmod(t,0.93) < 0.69 and p.linked))
			check(name+"spawn",p.bracket == (t >= 0.52 and t < 1.65))
			if v.key == "R6":
				check(name+"dash_core",rec.dash.core == (t > 0.54 and t < 0.72 - 0.00001))
				check(name+"fixed_dash_end",absf(float(rec.dash.craft.world[0]) - minf(maxf(t-0.54,0)*20,3.60)) < 0.001)
				if t == 0.58:
					check(name+"concurrent",rec.death.clouds > 0 and p.packet and p.bracket and rec.dash.core and rec.shots.size() > 0)
		"R5":
			check(name+"integrity",rec.guard.integrity == [6,2,2,1,0,3,3][v.cue])
			check(name+"supply",rec.guard.local_marker == (v.cue not in [4,6]) and rec.guard.supply == rec.guard.local_marker)
		"R3":
			check(name+"source",rec.zones.S.infected == (t < 3.65))
			if t in [1.68,3.82,4.12]:
				check(name+"low_flow",not rec.network.ground_packets.is_empty())
				for point in rec.network.ground_packets:
					check(name+"ground_height",absf(point[1] - 0.067) < 0.001)
			if t == 2.64:
				check(name+"reinfection",rec.network.last.action == "reinfect" and rec.network.last.restored.size() == 3)
		"H":
			check(name+"repair_state",rec.actors["H-01"].state == ["ready","full","spent"][PLAN.H.find(t)])
		"CP03":
			check(name+"cp_state",rec.actors["CP-03"].state == ["ready","failed","active"][PLAN.CP03.find(t)])

func image() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return v.stage.get_texture().get_image()

func snap(label: String) -> void:
	var img := await image()
	check(label+" raster",img.get_size()==Vector2i(1920,1080) and img.save_png(output.path_join(label+".png"))==OK)

func stills() -> void:
	for key: String in PLAN:
		v.select_room(key)
		for t: float in PLAN[key]:
			v.sample_at(t)
			var tag := "%s-%03d" % [key,roundi(t*100)]
			var full := state()
			expected(full)
			report.frames[tag] = full
			for g in 3:
				v.grade = g
				v.apply_grade()
				check(tag+" protected state %d"%g,JSON.stringify(full)==JSON.stringify(state()))
				await snap(tag+"-g%d"%g)
	if v.key != "R5":
		v.select_room("R5")
	v.sample_at(2.54)
	for sample in [[-6.0,4.0],[-6.01,4.0],[-5.99,4.0]]:
		var player: Node3D = v.space.cleaner
		player.position = Vector3(sample[0],0,sample[1])
		v.events.supply.set_supply(true,player.position,2.54)
		var id := "R5-supply-%.2f" % sample[0]
		check(id+" marker",v.events.supply.receiver.visible == (float(sample[0]) >= -6.0))
		report.frames[id]=state()
		await snap(id)
	v.select_room("H")
	v.sample_at(2.15)
	v.set_probe(2)
	var overlap := state()
	v.set_target_shown(true)
	await snap("H-overlap-player-on")
	v.set_target_shown(false)
	await snap("H-overlap-player-off")
	report.frames["H-overlap"] = overlap
	check("artificial coincident H xz",Vector2(overlap.actors.CLEANER.world[0],overlap.actors.CLEANER.world[2]) == Vector2(overlap.actors["H-01"].world[0],overlap.actors["H-01"].world[2]))

func clip() -> void:
	v.select_room("R6")
	for g in [0,2]:
		v.grade = g
		var folder := output.path_join("clip%d"%g)
		DirAccess.make_dir_recursive_absolute(folder)
		for i in 120:
			v.sample_at(i/60.0)
			var img := await image()
			if img.save_jpg(folder.path_join("%04d.jpg"%i),0.985) != OK:
				failed.append("movie write %d"%i)
		report.clips[str(g)] = {"frames":120,"fps":60,"room":"R6","start":0,"end_exclusive":2}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	v = Viewer.instantiate()
	root.add_child(v)
	await process_frame
	report["engine"] = Engine.get_version_info().string
	report["device"] = RenderingServer.get_video_adapter_name()
	report["renderer"] = RenderingServer.get_current_rendering_method()
	report["msaa_3d"] = v.stage.msaa_3d
	await stills()
	await clip()
	report["failures"] = failed
	var file := FileAccess.open(output.path_join("events.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(report,"  "))
	file.close()
	v.free()
	await process_frame
	print("F2 ",report.checks.size()," checks; failures ",failed)
	quit(int(not failed.is_empty()))
