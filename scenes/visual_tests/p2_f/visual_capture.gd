extends SceneTree

const Scene := preload("res://scenes/visual_tests/p2_f/inspection.tscn")
var panel
var out: String
var raw: String
var data := {"frames":{},"tracks":{},"clips":{},"boss":{},"wall":{},"loads":{},"pairs":[]}
var failures := []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)

func image() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return panel.view.stage.get_texture().get_image()

func still(name: String) -> void:
	var img := await image()
	check(img.get_size()==Vector2i(1920,1080),name+" dimensions")
	check(img.save_png(out.path_join(name+".png"))==OK,name+" write")
	data.frames[name] = {"seconds":panel.clock,"mode":panel.mode,"counts":panel.get_shot_counts()}

func vec(p: Vector2) -> Array:
	return [p.x,p.y]

func tracks() -> Array:
	var table := []
	if is_instance_valid(panel.flights):
		for tr in panel.flights.tracks:
			table.append([tr.kind,tr.emitter,vec(tr.origin),vec(tr.velocity),tr.born,tr.end])
	elif panel.level == 2:
		for i in panel.view.rounds.size():
			var node: Node3D = panel.view.rounds[i]
			var kind := node.scene_file_path.get_file().get_basename().to_upper()
			table.append([kind,"mixed",vec(panel.view.starts[i]),vec(panel.view.velocities[i]),0,1.2])
	return table

func phase_sample(label: String) -> void:
	var e = panel.view.events
	var values := []
	for t in [0.42,1.12,1.88,2.83,3.20,3.50,4.70,4.86,5.02,5.32]:
		panel.sample_at(t)
		var ref_count := 0
		for r in e.remnants:
			ref_count += int(r.shot.visible)
		var extra := 0
		for tr in panel.flights.tracks:
			extra += int(tr.actor.visible)
		var emitted := 0
		for shot in e.scan.shots:
			emitted += int(shot.visible)
		values.append({"excerpt":t,"phase_iii_s":5.5+t-3.2 if t>=3.2 else null,
			"phase_pose":e.phase_pose,"reference_remnants":ref_count,"extra_remnants":extra,
			"visible_B05":emitted,"all":panel.get_shot_counts(),"source":e.source.visible,
			"peripheral":e.peripheral.visible,"lock":e.scan.locked,"starts":e.scan.starts.map(vec)})
	data.boss[label] = values
	check(values[5].reference_remnants==6,label+" lock remnants")
	check(values[6].reference_remnants==0,label+" first volley remnants")
	check(values[6].visible_B05==3 and values[7].visible_B05==6 and values[8].visible_B05==9,label+" volleys")
	if label=="synthetic":
		check(values[6].extra_remnants>0,label+" concurrent remnants")

func movie(name: String, start: float, frames: int) -> void:
	DirAccess.make_dir_recursive_absolute(raw.path_join(name))
	for i in frames:
		panel.sample_at(start+i/60.0)
		var img := await image()
		if img.save_jpg(raw.path_join("%s/%04d.jpg"%[name,i]),0.98)!=OK:
			failures.append("movie frame "+name+str(i))
	data.clips[name] = {"start":start,"frames":frames,"fps":60}

func body_row(tr: Dictionary, id: int) -> Array:
	var cam: Camera3D = panel.view.room.camera
	var body: MeshInstance3D = tr.actor.get_node("Body")
	var point := cam.unproject_position(body.global_position)
	var half: Vector2
	if tr.kind != "W":
		var edge := cam.unproject_position(body.global_position+cam.global_basis.x*0.4425)
		half = Vector2.ONE*point.distance_to(edge)
	else:
		half = Vector2.ZERO
		var box := body.mesh.get_aabb()
		for i in 8:
			half = half.max((cam.unproject_position(body.to_global(box.get_endpoint(i)))-point).abs())
	return [id,tr.kind,snappedf(point.x,0.01),snappedf(point.y,0.01),snappedf(half.x,0.01),snappedf(half.y,0.01)]

func sample_load(k: int) -> void:
	var seq := []
	var table := tracks()
	for i in roundi(panel.period*60):
		panel.sample_at(i/60.0)
		var rows := []
		if is_instance_valid(panel.flights):
			for j in panel.flights.tracks.size():
				var tr: Dictionary = panel.flights.tracks[j]
				if tr.actor.visible:
					rows.append(body_row(tr,j))
		elif k==2:
			for j in panel.view.rounds.size():
				var node: Node3D = panel.view.rounds[j]
				rows.append(body_row({"actor":node,"kind":"W" if j==21 else table[j][0]},j))
		seq.append({"frame":i,"counts":panel.get_shot_counts(),"bodies":rows})
	data.loads[str(k)] = seq
	data.tracks[str(k)] = table
	if k >= 3:
		check(not seq[60].bodies.is_empty(),"empty load "+str(k))

func pair(name: String, a: Dictionary, b: Dictionary) -> void:
	var cam: Camera3D = panel.view.room.camera
	var middle: Vector2 = (cam.unproject_position(a.actor.global_position)+cam.unproject_position(b.actor.global_position))/2.0
	var roi := Rect2i(Vector2i(middle)-Vector2i(100,70),Vector2i(200,140))
	for tr in [a,b]:
		tr.actor.get_node("Halo").hide()
	for mask in 4:
		a.actor.visible = (mask & 1)!=0
		b.actor.visible = (mask & 2)!=0
		var img := await image()
		img.get_region(roi).save_png(out.path_join("%s-%d.png"%[name,mask]))
	for tr in [a,b]:
		tr.actor.show()
		tr.actor.get_node("Halo").show()
	data.pairs.append({"name":name,"roi":[roi.position.x,roi.position.y,200,140],"time":panel.clock,
			"tracks":[panel.flights.tracks.find(a),panel.flights.tracks.find(b)]})

func pairs() -> void:
	panel.sample_at(1.25)
	var found := {}
	for i in panel.flights.tracks.size():
		var a: Dictionary = panel.flights.tracks[i]
		if not a.actor.visible or a.kind=="W":
			continue
		var row := body_row(a,i)
		for j in range(i+1,panel.flights.tracks.size()):
			var b: Dictionary = panel.flights.tracks[j]
			if not b.actor.visible or b.kind=="W" or b.kind==a.kind:
				continue
			var other := body_row(b,j)
			var gap: float = Vector2(row[2],row[3]).distance_to(Vector2(other[2],other[3]))-row[4]-other[4]
			var tag := "visible-gap" if gap>2.0 and gap<12.0 else ("overlap" if gap < -2.0 else "")
			if tag != "" and not found.has(tag):
				await pair(tag,a,b)
				found[tag] = true
			if found.size()==2:
				return
	check(found.size()==2,"two diagnostic pairs")

func edge(k: int) -> void:
	panel.set_edge(k)
	panel.set_paused(true)
	var key: String = panel.EDGE_KEYS[k]
	panel.sample_at(0.75)
	await still("edge-"+key)
	var target: Node3D = panel.flights.tracks[3].actor
	target.get_node("Halo").hide()
	target.get_node("Trail").hide()
	var rows := []
	for i in 58:
		panel.sample_at(i/60.0)
		if not target.visible:
			continue
		var center: Vector2 = panel.view.room.camera.unproject_position(target.global_position)
		var roi := Rect2i(Vector2i(center)-Vector2i(28,28),Vector2i(56,56))
		var first := (await image()).get_region(roi)
		target.hide()
		var second := (await image()).get_region(roi)
		var pixels := 0
		for y in 56:
			for x in 56:
				var c := first.get_pixel(x,y)
				var d := second.get_pixel(x,y)
				if maxf(absf(c.r-d.r),maxf(absf(c.g-d.g),absf(c.b-d.b)))>=4.0/255:
					pixels += 1
		rows.append([i,vec(center),pixels])
	data.wall[key] = rows
	check(rows.size()>30,key+" wall samples")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	raw = args[1]
	panel = Scene.instantiate()
	root.add_child(panel)
	await process_frame
	data["engine"] = Engine.get_version_info().string
	data["device"] = RenderingServer.get_video_adapter_name()
	data["renderer"] = RenderingServer.get_current_rendering_method()
	data["msaa"] = panel.view.stage.msaa_3d
	for k in 5:
		panel.set_load_level(k)
		panel.set_paused(true)
		sample_load(k)
		panel.sample_at(0.70 if k<3 else 1.25)
		await still("load-%d"%k)
		if k==4:
			await pairs()
			await movie("XL-synthetic",0,120)
	panel.set_single_fx()
	panel.set_paused(true)
	panel.sample_at(0.28)
	await still("transfer")
	for k in 4:
		await edge(k)
	for stress in [false,true]:
		panel.set_boss(stress)
		panel.set_paused(true)
		var tag := "synthetic" if stress else "reference"
		phase_sample(tag)
		panel.sample_at(3.80)
		await still("boss-lock-"+tag)
		await movie("boss-"+tag,3.2 if stress else 0,174 if stress else 369)
	data["failures"] = failures
	data["checks"] = checks
	var file := FileAccess.open(out.path_join("samples.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(data))
	file.close()
	panel.free()
	await process_frame
	print("F1 ",checks," ",failures)
	quit(int(not failures.is_empty()))
