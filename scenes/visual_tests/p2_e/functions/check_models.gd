extends SceneTree

const Entity := preload("res://assets/functions/entity.gd")
const Cleaner := preload("res://assets/models/p2_c/cleaner.tscn")
const Infection := preload("res://assets/infection/ground.tres")
const STATES := {
	"file": ["infected","partial","cleansed","restored"],
	"repair": ["infected","conditional","ready","full","success","spent"],
	"checkpoint": ["ready","success","skipped","failed","active"],
	"crystal": ["locked","unlocked","ready","success","spent"],
	"guardian": ["intact","hit","low","destroyed","stable"],
	"portal": ["locked","ready","transit","arrived"],
}
var checks := {}
var measurements := {}
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(label: String, passed: bool) -> void:
	checks[label] = passed
	if not passed:
		failures.append(label)

func _xyz(v: Vector3) -> Array:
	return [snappedf(v.x,0.00001),snappedf(v.y,0.00001),snappedf(v.z,0.00001)]

# Measure submitted vertices after all parent transforms. Hidden FX never enlarge a resting model.
func _bounds(model: Node3D) -> Dictionary:
	var lo := Vector3(INF,INF,INF)
	var hi := Vector3(-INF,-INF,-INF)
	var vertices := 0
	var surfaces := 0
	for item: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not item.is_visible_in_tree() or not item.mesh:
			continue
		for surface in item.mesh.get_surface_count():
			surfaces += 1
			var positions: PackedVector3Array = item.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in positions:
				var world := item.global_transform*vertex
				lo = lo.min(world)
				hi = hi.max(world)
				vertices += 1
	return {"min":_xyz(lo),"max":_xyz(hi),"size":_xyz(hi-lo),"visible_vertices":vertices,"visible_surfaces":surfaces}

func _model(kind: String, compact := false) -> Node3D:
	var model := Entity.new()
	model.configure(kind,compact)
	root.add_child(model)
	return model

func _check_states(k: String, e) -> void:
	var states := {}
	for state: String in STATES[k]:
		var count := 4 if state == "hit" else (2 if state == "low" else (0 if state == "destroyed" else 6))
		e.set_state(state,count)
		e.sample(0.35)
		var geom := _bounds(e)
		states[state] = geom
		check(k+"/"+state+"/visible_geometry",geom.visible_surfaces>2 and geom.min[1]>=-0.002)
		match k:
			"file":
				check(k+"/"+state+"/surface", (e.face.material_override==Infection)==(state in ["infected","partial"]))
			"repair":
				check(k+"/"+state+"/surface",(e.face.material_override==Infection)==(state=="infected"))
				check(k+"/"+state+"/reward_fx",e.feedback.visible==(state=="success"))
			"checkpoint":
				check(k+"/"+state+"/verified",e.badges.Verified.visible==(state in ["success","active"]))
				check(k+"/"+state+"/rejected",e.badges.Rejected.visible==(state=="failed"))
				check(k+"/"+state+"/skipped",e.badges.Bypass.visible==(state=="skipped"))
				check(k+"/"+state+"/write_fx",e.feedback.visible==(state=="success"))
			"crystal":
				check(k+"/"+state+"/octahedron",e.moving.visible==(state!="spent"))
			"guardian":
				var lit := 0
				for segment in e.segments:
					lit += int(segment.material_override!=Entity.palette.graphite)
				check(k+"/"+state+"/count", lit==count and e.segments.size()==6)
				check(k+"/"+state+"/seated_core",e.badges.Latched.visible==(state=="stable"))
			"portal":
				check(k+"/"+state+"/direction",e.badges.Direction.visible==(state!="locked"))
				check(k+"/"+state+"/rails",(e.lamps[0].material_override==Entity.palette.amber)==(state=="locked"))
	measurements[k] = states

func _run() -> void:
	for kind: String in STATES:
		var e = _model(kind)
		_check_states(kind,e)
		var structure := e.find_children("*","",true,false).size()
		for _i in 8:
			for key in STATES[kind]:
				e.set_state(key,2)
				e.sample(0.67)
		e.set_state(STATES[kind][0])
		e.sample(0.35)
		check(kind+"/deterministic_reset", _bounds(e)==measurements[kind][STATES[kind][0]])
		check(kind+"/reuse", e.find_children("*","",true,false).size()==structure)
		check(kind+"/no_collision_nodes",e.find_children("*","CollisionObject3D",true,false).is_empty())
		if kind == "guardian":
			for i in 7:
				e.set_state("hit",i)
				var lit := 0
				for seg in e.segments:
					lit += int(seg.material_override!=Entity.palette.graphite)
				check("guardian/input_%d"%i,lit==i)
		e.free()
	var compact = _model("checkpoint",true)
	var m := _bounds(compact)
	measurements["CP-03_compact_ready"] = m
	check("compact/low_profile",m.size[0]<1.25 and m.size[1]<0.20 and m.size[2]<1.0)
	check("compact/no_collision",compact.find_children("*","CollisionObject3D",true,false).is_empty())
	compact.free()
	var player := Cleaner.instantiate() as Node3D
	root.add_child(player)
	measurements["CLEANER_reference"] = _bounds(player)
	player.free()
	var report := {"method":"World vertices of every visible surface at t=0.35 s; local test origin (0,0,0). Compact CP and CLEANER sampled at rest. Zero collision shapes attached to models.","checks":checks,"count":checks.size(),"failures":failures,"bounds_xyz":measurements}
	var args := OS.get_cmdline_user_args()
	if args.size()>0:
		var file := FileAccess.open(args[0],FileAccess.WRITE)
		if file == null:
			push_error("Cannot open model report")
			quit(1)
			return
		file.store_string(JSON.stringify(report,"  ")+"\n")
		file.close()
	print("E4 models %d checks, failures: %s"%[checks.size(),str(failures)])
	quit(int(not failures.is_empty()))

