extends Node3D

# Only the paid ability starts this view. Sample the physics path to keep the
# core on the real body and the extraction stream inside a stopped wall path.
const Mask := preload("res://assets/effects/p2_d/grid_mask.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const GRAPHITE := Color("#3c474a")
const PORCELAIN := Color("#dbdcd0")
const TRAIL_SECONDS := 0.066

var _masks: Array[Dictionary] = []
var _core: Node3D
var _stream := Fragments.new()
var _history: Array[Dictionary] = []
var _start := 0.0


func bind(model: Node3D) -> void:
	# The P2-C wrapper owns six independent pieces. Shells lead the grid
	# removal; preserve each material for the untouched normal pose.
	for part: MeshInstance3D in model.get_node("Model").find_children("*","MeshInstance3D",true,false):
		var mask := Mask.new()
		mask.bind(part)
		_masks.append({"mask":mask, "shell":part.name == &"NoseCap" or str(part.name).begins_with("Shell")})
	_core = build_core()
	model.get_node("Center").add_child(_core)
	_core.hide()
	add_child(_stream)
	_stream.configure(&"extract", 44, PORCELAIN, GRAPHITE, 0.078, 0.21, 23)
	_stream.hide()


func start(point: Vector3, at: float) -> void:
	_start = at
	_history.assign([{"at":at, "point":point}])


func sample(at: float, dt: float, path: Array[Dictionary], duration: float) -> void:
	for segment in path:
		_history.append({"at":at+dt*segment.t1, "point":segment.to})
	var latest: Dictionary = _history.back()
	var p := clampf((latest.at-_start)/duration, 0.0, 1.0)
	var amount := smoothstep(0,0.2,p)*(1.0-smoothstep(0.8,1.0,p))
	for part in _masks:
		part.mask.set_progress(minf(1, amount*(1.22 if part.shell else 1.0)))
	_core.show()
	_core.scale = Vector3.ONE*lerpf(0.36,1.0,amount)
	var time: float = latest.at - TRAIL_SECONDS
	while _history.size() > 1 and _history[1].at <= time:
		_history.pop_front()
	var tail: Vector3 = _history[0].point
	if _history.size() > 1 and time > _history[0].at:
		var f: float = (time-_history[0].at)/(_history[1].at-_history[0].at)
		tail = tail.lerp(_history[1].point, f)
	var head := _core.global_position
	tail.y = head.y
	_stream.sample(p, tail.lerp(head,smoothstep(0.8,1.0,p)), head)


func finish() -> void:
	for part in _masks:
		part.mask.restore()
	_core.hide()
	_stream.hide()
	_history.clear()


func reframe(offset: Vector3) -> void:
	for sample_point in _history:
		sample_point.point += offset


# Same two-layer faceted data core as the P2-D CLEANER presentation.
func build_core() -> Node3D:
	var core := Node3D.new()
	core.name = "DashDataCore"
	for layer in 2:
		var radius := 0.23 if layer == 0 else 0.115
		var length := 0.34 if layer == 0 else 0.28
		var points := [Vector3(0,0,-length), Vector3(radius,0,0.10), Vector3(0,0,0.19), Vector3(-radius,0,0.10)]
		var mesh := ImmediateMesh.new()
		var material := StandardMaterial3D.new()
		material.albedo_color = GRAPHITE if layer == 0 else PORCELAIN
		material.roughness = 0.62
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
		for i in 4:
			var apex := Vector3(0,0.10,-0.04)
			var a: Vector3 = points[i]
			var b: Vector3 = points[(i+1)%4]
			var normal := (b-apex).cross(a-apex).normalized()
			for vertex: Vector3 in [apex,a,b]:
				mesh.surface_set_normal(normal)
				mesh.surface_add_vertex(vertex)
		mesh.surface_end()
		var face := MeshInstance3D.new()
		face.mesh = mesh
		face.position.y = layer*0.047
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.add_child(face)
	return core
