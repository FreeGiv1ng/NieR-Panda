extends SceneTree

const G := preload("res://scripts/combat/geometry.gd")
const P := preload("res://scripts/combat/parts.gd")
const MODEL := preload("res://assets/models/p2_c/block_shield.tscn")
const ROOM := preload("res://scripts/world/world_room.gd")
const SPEC := preload("res://scripts/world/room_spec.gd")
const WORLD := preload("res://scripts/combat/combat_world.gd")
const SHOTS := preload("res://tools/p3_c/fixture_shots.gd")
const STEP := 1.0 / 60.0
const H := 0.58
var parts: Dictionary
var file: FileAccess
var report := {"assertions": [], "parts": {}, "cases": [], "thin_walls": [], "room": [], "route": []}
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func ck(label: String, ok: bool) -> void:
	report.assertions.append({"check": label, "passed": ok})
	if not ok:
		failures += 1
		printerr(label)


func xy(v: Vector2) -> Array:
	return [v.x, v.y]


func mesh_report(mesh: MeshInstance3D) -> Dictionary:
	var edges := {}
	var faces := mesh.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		for j in 3:
			var a := str((faces[i+j] * 1000000).round())
			var b := str((faces[i+(j+1)%3] * 1000000).round())
			var id := a+"|"+b if a < b else b+"|"+a
			edges[id] = edges.get(id, 0) + 1
	var closed := not edges.is_empty()
	for count in edges.values():
		closed = closed and count == 2
	return {"triangles": faces.size()/3, "edges":edges.size(), "closed":closed,
		"relative_mesh_transform":str(mesh.global_transform), "material_override":str(mesh.material_override.resource_name) if mesh.material_override else ""}


func run() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	file = FileAccess.open(dir + "/frames.csv", FileAccess.WRITE)
	file.store_line("case,tick,t0,shot_x,shot_z,shot_end_x,shot_end_z,target_x,target_z,yaw,white_entry,black_entry")
	var model := MODEL.instantiate()
	root.add_child(model)
	parts = P.read_parts(model, H)
	for key: String in P.NAMES:
		var part: MeshInstance3D = model.find_child(P.NAMES[key], true, false)
		var info := mesh_report(part)
		info.section = []
		for p in parts[key].section:
			info.section.append(xy(p))
		report.parts[key] = info
		ck(key + " mesh watertight after welding coincident verts", info.closed)
		ck(key + " section has four corners", info.section.size() == 4)
	if parts.size() != 2:
		push_error("Missing mesh cross section")
		quit(1)
		return
	projectile_bounds()
	thin_walls()
	round_contacts()
	var identity := Transform3D.IDENTITY
	card("front_white_then_black", Vector2(0,-2),Vector2.DOWN,16, identity,identity,"white")
	card("side_black", Vector2(-2,0.3),Vector2.RIGHT,16,identity,identity,"black")
	card("rear_black", Vector2(0,2),Vector2.UP,16,identity,identity,"black")
	card("side_joint_true_tie", Vector2(-2,-0.105),Vector2.RIGHT,16,identity,identity,"both")
	card("front_edge_tangent", Vector2(0.52,-2),Vector2.DOWN,16,identity,identity,"both")
	card("front_edge_outside", Vector2(0.5202,-2),Vector2.DOWN,16,identity,identity,"miss")
	card("front_edge_inside", Vector2(0.519,-2),Vector2.DOWN,16,identity,identity,"white")
	card("birth_in_black", Vector2(0,0.35),Vector2.RIGHT,16,identity,identity,"black")
	card("birth_in_white", Vector2(0,-0.16),Vector2.RIGHT,16,identity,identity,"both")
	card("birth_on_joint", Vector2(0,-0.105),Vector2.RIGHT,16,identity,identity,"both")
	card("front_diagnostic_1500", Vector2(0,-2),Vector2.DOWN,1500,identity,identity,"white")
	var moving := Transform3D(Basis(Vector3.UP, 0.72),Vector3(0.15,0,0.1))
	card("turn_and_translate", Vector2(-2,0.32),Vector2.RIGHT,16,identity,moving,"black")
	var rotated := Transform3D(Basis(Vector3.UP, PI/2),Vector3(1,0,2))
	card("transformed_front", Vector2(-1,2),Vector2.RIGHT,16,rotated,rotated,"white")
	var spec := SPEC.new()
	spec.card = "R1"
	var room := ROOM.create(spec)
	root.add_child(room)
	var walls := G.wall_shapes(room)
	for wall in walls:
		var bounds: Rect2 = wall.bounds
		var point := bounds.get_center()
		var f := point.normalized()
		var d := point * 2
		var t := G.wall_entry(Vector2.ZERO,d,f,wall,"player")
		ck(wall.id+" derived from actual physics shape", t >= 0 and t < 0.5)
		report.room.append({"id":wall.id,"position":xy(bounds.position),"size":xy(bounds.size),"fraction":t,"impact_center":xy(t*d)})
	ck("R1 closed exit included; south entry is solid", walls.filter(func(w): return w.id.begins_with("GateBarrier")).size()==1 and walls.any(func(w):return w.id=="GateBarrier/Exit"))
	await legal_route(room)
	file.close()
	var result := FileAccess.open(dir + "/results.json",FileAccess.WRITE)
	result.store_line(JSON.stringify(report, "  ", true, true))
	result.close()
	var replay := {"parts": {}, "cases": []}
	for key: String in report.parts:
		replay.parts[key] = report.parts[key].section
	for c: Dictionary in report.cases:
		var card_data := c.duplicate()
		card_data.settlements = {}
		for policy: String in c.settlements:
			var sample: Dictionary = c.settlements[policy]
			var exits: Array = sample.events.filter(func(e):return e.type=="exit")
			card_data.settlements[policy] = {"hp":sample.target_hp,
				"at":exits[0].time if exits else -1,"reason":exits[0].reason if exits else ""}
		replay.cases.append(card_data)
	var page := FileAccess.get_file_as_string("res://tools/p3_c/geometry_review.template")
	var html := FileAccess.open(dir + "/review.html",FileAccess.WRITE)
	html.store_string(page.replace("__CAPTURE__",JSON.stringify(replay, "", true, true)))
	html.close()
	room.free()
	model.free()
	print("P3C geometry: ",report.assertions.size()," assertions; failures=",failures)
	quit(0 if failures == 0 else 1)


func projectile_bounds() -> void:
	var measured := {}
	for kind in ["player","y","n"]:
		var node: Node3D = load("res://assets/projectiles/p2_c/"+kind+".tscn").instantiate()
		var body: MeshInstance3D = node.get_node("Body")
		var bounds: AABB = body.transform * body.mesh.get_aabb()
		var size := bounds.size
		measured[kind] = [size.x,size.y,size.z]
		var expected := Vector3(0.22,0.22,0.52) if kind=="player" else Vector3.ONE*0.885
		ck(kind+" mesh body dimensions",size.distance_to(expected)<0.00001)
		node.free()
	report.body_sizes = measured


func thin_walls() -> void:
	for speed: float in [16.0,120.0,1500.0]:
		for incidence: float in [0.0,25.0,-40.0]:
			var angle := deg_to_rad(incidence)
			var f := Vector2(sin(angle),cos(angle))
			var wall := {"polygon":PackedVector2Array([Vector2(-8,-0.025),Vector2(8,-0.025),Vector2(8,0.025),Vector2(-8,0.025)])}
			var start := -f*1.5
			var pos := start
			var d := f*speed*STEP
			var found := false
			for tick in 20:
				var t := G.wall_entry(pos,d,f,wall,"player")
				if t >= 0:
					var point := pos+d*t
					var expected_z := -0.025 - G.HALF_LENGTH*absf(f.y) - G.HALF_WIDTH*absf(f.x)
					ck("thin wall %s at %s" % [speed,incidence], absf(point.y-expected_z)<0.000005)
					report.thin_walls.append({"speed":speed,"angle":incidence,"start":xy(start),"delta":xy(d),"tick":tick,"fraction":t,"time_s":(tick+t)*STEP,"center":xy(point),"expected_z":expected_z})
					found = true
					break
				pos += d
			ck("continuous thin wall hit %s at %s" % [speed,incidence],found)


func round_contacts() -> void:
	var r := G.ORB_RADIUS
	ck("Y initial overlap", G.box_circle_entry(Vector2.ZERO,Vector2.ZERO,Vector2.UP,Vector2(0.11+r,0),Vector2.ZERO,r)==0)
	ck("Y initial outside", G.box_circle_entry(Vector2.ZERO,Vector2.ZERO,Vector2.UP,Vector2(0.11+r+0.0001,0),Vector2.ZERO,r)<0)
	ck("Y moving round corner tangent", absf(G.box_circle_entry(Vector2.ZERO,Vector2.DOWN,Vector2.UP,Vector2(0.11+r,1.26),Vector2.UP,r)-0.5)<0.00012)
	ck("player hazard grazing",absf(G.circle_entry(Vector2(-1,r+0.30),Vector2(2,0),r+0.30)-0.5)<0.00015)
	ck("circle endpoint contact",absf(G.circle_entry(Vector2(1+r,0),Vector2.LEFT,r)-1)<0.000001)
	ck("high-speed tangent",absf(G.circle_entry(Vector2(-12.5,r),Vector2(25,0),r)-0.5)<0.00002)


func card(label: String, start: Vector2, direction: Vector2, speed: float,
		before: Transform3D, after: Transform3D, expected: String) -> void:
	var hits := {}
	var duration := 18
	for i in duration:
		var a := before.interpolate_with(after,float(i)/duration)
		var b := before.interpolate_with(after,float(i+1)/duration)
		var delta := direction*speed*STEP
		var center := start + delta*i
		var row := {"white":-1.0, "black":-1.0}
		for h in P.contacts(parts,a,b,center,delta,direction):
			row[h.part]=h.t
			if not hits.has(h.part):
				hits[h.part]={"time_s":(i+h.t)*STEP,"tick":i,"fraction":h.t,"center":xy(center+delta*h.t)}
		file.store_csv_line(PackedStringArray([label,i,i*STEP,center.x,center.y,(center+delta).x,(center+delta).y,a.origin.x,a.origin.z,a.basis.get_euler().y,row.white,row.black]))
	var white: float = hits.get("white",{}).get("time_s",INF)
	var black: float = hits.get("black",{}).get("time_s",INF)
	var first := "miss"
	if minf(white,black)<INF:
		first = "both" if absf(white-black)<0.0000001 else ("white" if white < black else "black")
	ck(label+" earliest "+expected, first==expected)
	if label=="turn_and_translate":
		# Independent overlap oracle: engine polygon intersection sampled at
		# 40 kHz, using rigid pose at absolute time (not the CCD search).
		var oracle := -1.0
		for n in 12001:
			var s := float(n)/40000
			var pose := before.interpolate_with(after,s/(duration*STEP))
			var shot := G.shot_polygon(start+direction*speed*s,direction)
			if not Geometry2D.intersect_polygons(shot,P.world_poly(parts.black.section,pose)).is_empty():
				oracle = s
				break
		ck("turning contact independently bracketed at 40 kHz", oracle >= 0 and absf(oracle-black)<0.00005)
		report.turn_oracle_s = oracle
	var runs := {}
	for policy: String in ["white","black","reject_birth",""]:
		var world := WORLD.new()
		root.add_child(world)
		var events := []
		world.resolved.connect(func(event: Dictionary): events.append(event.duplicate(true)))
		world.add_parts_target("fixture",parts,before,5,policy)
		var id := SHOTS.player(world,Vector3(start.x,H,start.y),Vector3(direction.x,0,direction.y),0.0,speed)
		for tick in duration:
			world.targets.fixture.next_pose = before.interpolate_with(after,float(tick+1)/duration)
			world.step(tick*STEP,STEP,[])
		var born_inside := label.begins_with("birth_")
		var actual_part := policy if expected=="both" else expected
		if policy.is_empty() and born_inside:
			actual_part = ""
		if policy == "reject_birth":
			if born_inside:
				actual_part = "birth_rejected"
			elif expected == "both":
				actual_part = ""
		var expected_hp := 4 if actual_part=="black" else 5
		var exits := events.filter(func(e):return e.type=="exit")
		var reason := "part_pending" if actual_part.is_empty() else actual_part
		var exit_ok: bool = exits.is_empty() if reason=="miss" else (exits.size()==1 and exits[0].reason==reason and absf(exits[0].time-minf(white,black))<0.0000005)
		ck(label+" "+policy+" actual HP, exit and time",world.targets.fixture.hp==expected_hp and exit_ok)
		runs["unselected" if policy.is_empty() else policy] = {"id":id,"target_hp":world.targets.fixture.hp,"events":events}
		world.free()
	report.cases.append({"case":label,"start":xy(start),"direction":xy(direction),"speed":speed,
		"poses":[[before.origin.x,before.origin.z,before.basis.get_euler().y],[after.origin.x,after.origin.z,after.basis.get_euler().y]],
		"all_candidate_hits_including_after_exit":hits,"first":first,"settlements":runs})


func legal_route(room: Node3D) -> void:
	var player = room.get_node("Cleaner")
	player.set_replay_enabled(true)
	var initial: Vector3 = player.global_position
	# Place the stationary test model two units east of the player's initial
	# point. Move around the back using only genuine WASD-equivalent input.
	var pose := Transform3D(Basis.IDENTITY,initial + Vector3(2,0,0))
	var camera: Camera3D = room.get_node("Camera3D")
	var pointer := camera.unproject_position(pose.origin)
	var rear_window := 0
	var min_distance := INF
	for i in 48:
		var move := Vector2.DOWN if i < 18 else (Vector2.RIGHT if i<42 else Vector2.ZERO)
		player.set_replay_input(move,pointer,true)
		await physics_frame
		var p: Vector3 = player.global_position
		var f: Vector3 = player.aim_direction
		var muzzle: Vector3 = player.logical_muzzle(H)
		var forward := Vector2(f.x,f.z)
		var candidates := P.contacts(parts,pose,pose,Vector2(muzzle.x,muzzle.z),forward*5,forward)
		var first := "miss"
		var best := INF
		for item in candidates:
			if item.t < best:
				first = item.part
				best = item.t
		min_distance=minf(min_distance,p.distance_to(pose.origin))
		if first=="black" and p.z>pose.origin.z+1:
			rear_window+=1
		report.route.append({"tick":i,"move":xy(move),"player":xy(Vector2(p.x,p.z)),"target":xy(Vector2(pose.origin.x,pose.origin.z)),"logical_muzzle":xy(Vector2(muzzle.x,muzzle.z)),"first_part":first,"distance_to_first":best*5 if best < INF else -1.0})
	ck("R1 continuous non-overlapping route reaches rear output window",rear_window>=12 and min_distance>0.9)
	report.rear_window_ticks=rear_window
