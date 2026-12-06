extends SceneTree

const Core := preload("res://scripts/world/core_body.gd")
const Session := preload("res://scripts/core/game_session.gd")
const Spec := preload("res://scripts/world/room_spec.gd")
const T := preload("res://scripts/combat/tuning.gd")
const DT := 1.0/60
const C := Vector2(0,-2)
var session := Session.new()
var player
var body: StaticBody3D
var at_center := C
var radius := 1.5
var out: String
var capture := false
var trace: FileAccess
var trial := ""
var checks := []
var observations := []
var frames := []
var failures := 0
var display_frames := 0
var sampled_steps := 0
var minimum := INF
var contact_steps := 0
var events: Array = []
var dash_payments := 0


func _initialize() -> void:
	process_frame.connect(func(): display_frames += 1)
	run.call_deferred()


func xz(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


func xyz(p: Vector2) -> Vector3:
	return Vector3(p.x,0,p.y)


# JSON otherwise formats Variant vectors as display strings rounded to six
# decimals. Keep numeric physics components at their stored precision.
func numeric(value: Variant) -> Variant:
	if value is Vector3 or value is Vector3i:
		return [value.x,value.y,value.z]
	if value is Vector2 or value is Vector2i:
		return [value.x,value.y]
	if value is Array:
		return value.map(numeric)
	if value is Dictionary:
		var result := {}
		for key in value:
			result[key] = numeric(value[key])
		return result
	return value


func ck(label: String, ok: bool) -> void:
	checks.append([trial,radius,label,ok])
	if not ok:
		failures += 1
		print("FAIL ",trial," ",radius," ",label)


func restart(center: Vector2, initial := Vector3.INF) -> void:
	var spec := Spec.new()
	spec.card = "B"
	if initial.is_finite():
		# A real prepared-room replacement with a diagnostic preferred spawn.
		# A CP-BOSS disk recovery separately starts in ACCESS, never here.
		var generation := session.generation
		var old_room := weakref(session.room) as WeakRef
		var ok := session.replace_room(spec,2403,Session.InfectionWorld.new(),5,5,100.0,initial)
		ck("replacement dropped old room generation",ok and session.generation == generation+1 and old_room.get_ref() == null)
	else:
		if session.active():
			session.stop()
		session.start(spec,2403)
	session.set_physics_process(false)
	player = session.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	body = Core.spawn(session.room,radius,xyz(center))
	at_center = center
	minimum = xz(player.position).distance_to(center)
	contact_steps = 0
	events.clear()
	dash_payments = 0
	session.combat.resolved.connect(func(e): events.append(e.duplicate(true)))
	session.resources.recorded.connect(func(entry):
		var row: Dictionary = entry.duplicate(true)
		row.erase("session_id") # Process allocation identity. Generation stays in the journal.
		events.append({"resource":row})
		if row.kind == "dash" and row.accepted:
			dash_payments += 1)
	await physics_frame


func tick(move: Vector2, aim := C, dash := false, pulse := false, shoot := false) -> void:
	await physics_frame
	var point: Vector2 = session.room.camera.unproject_position(xyz(aim))
	player.set_replay_input(move,point,true,shoot,dash,pulse)
	session._physics_process(DT)
	sampled_steps += 1
	var touch := false
	for collision: KinematicCollision3D in player.contacts:
		if collision.get_collider() == body:
			touch = true
	contact_steps += int(touch)
	var distance := xz(player.position).distance_to(at_center)
	var segment_gap := distance
	for piece: Dictionary in player.motion_path:
		var a := xz(piece.from)
		var b := xz(piece.to)
		var v := b-a
		var t := clampf((at_center-a).dot(v)/v.length_squared(),0,1) if a != b else 0.0
		segment_gap = minf(segment_gap,at_center.distance_to(a+t*v))
	minimum = minf(minimum,segment_gap)
	var shots := []
	for s: Dictionary in session.combat.shots.values():
		shots.append([s.id,s.kind,s.pos,s.speed,s.graze_state])
	trace.store_line(JSON.stringify(numeric({"case":trial,"r":radius,"center":at_center,"g":session.generation,
		"step":session.physics_step,"time":session.logic_seconds,"input":[move,aim,dash,pulse,shoot],
		"pos":player.position,"vel":player.motion_velocity,"aim":player.aim_direction,
		"muzzle":player.logical_muzzle(T.SHOT_HEIGHT),"segments":player.motion_path,"gap":segment_gap,
		"body_contact":touch,"hp":session.combat.hp,"energy":session.resources.energy,"shots":shots,
		"events":events}),"",true,true))
	events.clear()


func walk(goal: Vector2) -> void:
	for i in 420:
		var d := goal-xz(player.position)
		if d.length()<0.12:
			return
		await tick(d.normalized())
	ck("walk "+str(goal),false)


func park(goal: Vector2) -> void:
	for i in 150:
		var offset := goal-xz(player.position)
		if offset.length()<0.03 and player.motion_velocity.length()<0.05:
			return
		await tick((offset*2).limit_length())
		# The controller normalizes all nonzero input, so brake before the
		# destination rather than asking for analog speed.
		if offset.length()<0.58:
			for j in 9: await tick(Vector2.ZERO)
	ck("park "+str(goal),xz(player.position).distance_to(goal)<0.25)


func sample(label: String) -> void:
	observations.append({"trial":trial,"label":label,"r":radius,"position":player.position,"min_center_distance":minimum,
		"contacts":contact_steps,"physics_step":session.physics_step,"hp":session.combat.hp})


func approach_test() -> void:
	trial = "arena"
	await restart(C)
	var gap: float = radius + player.movement_radius
	await walk(C + Vector2.DOWN * (gap+0.6))
	for i in 30:
		await tick(Vector2.DOWN * -1.0)
	sample("front held")
	ck("front has continuous contact",contact_steps >= 10)
	await photograph("front")
	await tick(Vector2.UP,C,true)
	for i in 18:
		await tick(Vector2.UP)
	sample("front paid dash")
	var muzzle: Vector3 = player.logical_muzzle(T.SHOT_HEIGHT)
	await tick(Vector2.ZERO,C,false,false,true)
	var white: Dictionary = session.combat.shots.values().filter(func(s): return s.kind=="player").front()
	ck("paid white emitted at near muzzle",white.origin.distance_to(muzzle)<0.02 and white.dir.dot(player.aim_direction)>0.999)
	var born: Vector3 = white.origin
	for i in 5:
		await tick(Vector2.ZERO)
	ck("white trajectory independent of movement blocker",white.pos.distance_to(born)>0.8)
	observations.append({"trial":"close shot","r":radius,"origin":born,"step_6_position":white.pos,"dir":white.dir})
	# From the front, put a real Y on the opposite side and pay for a pulse
	# whose segment to that shot crosses the body center.
	var far := xyz(C + Vector2.UP * (radius+0.1)) + Vector3.UP*T.SHOT_HEIGHT
	var id := session.combat.spawn_shot("y",far,Vector3.RIGHT,session.logic_seconds,0)
	ck("opposite-side Y exists",id>0 and xz(player.position).distance_to(xz(far)) < T.PULSE_RADIUS)
	await tick(Vector2.ZERO,C,false,true)
	await tick(Vector2.ZERO)
	ck("paid pulse removes Y through body",not session.combat.shots.has(id) and session.resources.pulse_ready>session.logic_seconds)
	var begin: Vector2 = xz(player.position)
	var contacts_before := contact_steps
	for i in 15:
		await tick(Vector2(1,-0.55).normalized())
	ck("tangent moves while in contact",xz(player.position).distance_to(begin)>0.6 and contact_steps>contacts_before)
	sample("sliding")
	await walk(C+Vector2(3.2,1.7))
	await walk(C+Vector2(3.2,-2.5))
	await park(C+Vector2(0,-gap-0.6))
	for i in 22:
		await tick((C-xz(player.position)).normalized(),C,i==3)
	sample("rear paid dash from continuous route")
	ck("legal rear position",player.position.z < C.y-radius and xz(player.position).distance_to(C)<=gap+0.19)
	await photograph("rear")
	await walk(C+Vector2(0,-4.1))
	for i in 8: await tick(Vector2.ZERO)
	await photograph("rear-far")
	await walk(C+Vector2(-3.2,-2.5))
	await walk(C+Vector2(-3.2,0))
	for i in 23:
		await tick((C-xz(player.position)).normalized(),C,i==4)
	sample("left paid dash")
	await walk(C+Vector2(-3.4,0))
	await walk(C+Vector2(-2.8,2.8))
	for i in 32:
		await tick((C-xz(player.position)).normalized(),C,i==6)
	sample("diagonal paid dash")
	ck("four separate directional dash payments",dash_payments == 4)
	ck("entire ordinary and dash paths outside body",minimum>=gap-0.012)
	ck("body contact leaves life unchanged",session.combat.hp==5)
	var begin_escape: Vector2 = xz(player.position)
	for i in 15:
		await tick((begin_escape-C).normalized())
	ck("releases body and resumes maximum speed",xz(player.position).distance_to(begin_escape)>1 and player.motion_velocity.length()>7.45)


func narrow_test() -> void:
	trial = "narrow-corner-fixture"
	var c := Vector2(11.75,-9.70)
	await restart(c)
	await walk(Vector2(13.8,9))
	await walk(Vector2(13.8,-11.85))
	await walk(Vector2(9,-11.85))
	sample("through east and rear clearances")
	ck("passed rear and side corner corridors continuously",player.position.x<9.2 and player.position.z < c.y-radius)
	ck("corner paths preserve both radii",minimum>=radius+player.movement_radius-0.012)
	trial = "overlap-initialization"
	await restart(C,xyz(C))
	sample("coincident start repaired")
	ck("coincident root initializes outside blocker",xz(player.position).distance_to(C)>=radius+player.movement_radius)
	await tick(Vector2.DOWN)
	ck("control restored on ground",absf(player.position.y)<0.0001 and player.motion_velocity.length()>0.1)
	# Place body against east wall. The shortest exit from this initial
	# overlap points out of bounds; initialization must choose another exit.
	var wall := Vector2(14.49-radius,-2)
	await restart(wall,xyz(wall+Vector2.RIGHT*0.45))
	ck("wall-constrained recovery remains inside",absf(player.position.x)<14.5-player.movement_radius and xz(player.position).distance_to(wall)>=radius+player.movement_radius)
	sample("wall constrained initial recovery")


func mesh_envelope() -> Dictionary:
	var model := body.get_node("PandaCore")
	var inv: Transform3D = body.global_transform.affine_inverse()
	var rows := []
	for mesh_node: MeshInstance3D in model.get_node("Model").find_children("*","MeshInstance3D",true,false):
		var transform: Transform3D = inv*mesh_node.global_transform
		var min_xyz := Vector3.INF
		var max_xyz := -Vector3.INF
		var footprint := 0.0
		for surface in mesh_node.mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh_node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in vertices:
				var p: Vector3 = transform*v
				min_xyz = min_xyz.min(p)
				max_xyz = max_xyz.max(p)
				footprint = maxf(footprint,xz(p).length())
		rows.append({"part":str(mesh_node.name),"min":min_xyz,"max":max_xyz,"max_xz_radius":footprint})
	var refs := {}
	for n: Node3D in model.get_node("Reference").get_children():
		refs[str(n.name)] = {"local":inv*n.global_position}
		for k in n.get_meta_list():
			refs[str(n.name)][k]=n.get_meta(k)
	return {"mesh_vertices_local_bounds":rows,"references":refs}


func photograph(label: String) -> void:
	var prefix := "%d-%s" % [roundi(radius*100),label]
	var model: Node3D = player.get_node("Model")
	var panda := body.get_node("PandaCore") as Node3D
	var far: Vector3 = player.position + Vector3(0.87,T.SHOT_HEIGHT,-0.18)
	var id := session.combat.spawn_shot("n",far,(player.position-far).normalized(),session.logic_seconds,2.0,1,DT)
	var pose: Vector3 = player.position
	if not capture:
		await tick(Vector2.ZERO)
		return
	var orb: Node3D = session.combat.shots[id].view
	var camera: Camera3D = session.room.camera
	var projected := camera.unproject_position(player.position+Vector3.UP*0.55)
	var crop := Rect2i(Vector2i(projected)-Vector2i(85,68),Vector2i(170,136))
	# Six unique frozen frames provide two four-image comparisons with the
	# other measured actor held fixed. Preserve native pixels in all crops.
	for mask in [7,6,2,3,5,1]:
		model.visible = bool(mask&1)
		orb.visible = bool(mask&2)
		panda.visible = bool(mask&4)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		ck("capture valid "+str(mask),img != null and img.get_size()==Vector2i(1920,1080))
		if img == null: return
		var path := out.path_join("%s-%d.png"%[prefix,mask])
		ck("save crop "+str(mask),img.get_region(crop).save_png(path)==OK)
		if mask==7:
			ck("save native full frame",img.save_png(out.path_join(prefix+"-scene.png"))==OK)
	model.visible = true
	panda.visible = true
	orb.visible = true
	# Real one-step hazard lifetime. Rendering the six masks advances no clock.
	await tick(Vector2.ZERO)
	frames.append({"key":prefix,"player":pose,"hazard":far,"screen_center":projected,
		"crop_origin":[crop.position.x,crop.position.y],"size":[crop.size.x,crop.size.y]})


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	capture = args.size()>1 and args[1]=="render"
	root.size = Vector2i(1920,1080)
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.msaa_3d = Viewport.MSAA_4X
	trace = FileAccess.open(out.path_join("trace.jsonl"),FileAccess.WRITE)
	root.add_child(session)
	var envelope := {}
	for r: float in [1.2,1.5]:
		radius = r
		await approach_test()
		if envelope.is_empty():
			envelope = mesh_envelope()
		await narrow_test()
	trace.close()
	session.free()
	var f := FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failed":failures,"observations":observations,
		"physical_steps":sampled_steps,"display_frames":display_frames,"step_seconds":DT,
		"bounds":envelope,"frames":frames,"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"window":root.size,"msaa":root.msaa_3d},"\t",true,true))
	f.close()
	print("CORE checks=",checks.size()," failures=",failures)
	quit(int(failures>0))
