extends Node3D

# Isolated, externally sampled B05 excerpt. Time zero corresponds to phase III 5.5 s.
const Y := preload("res://assets/projectiles/p2_c/y.tscn")
const N := preload("res://assets/projectiles/p2_c/n.tscn")
const BODY := preload("res://assets/projectiles/p2_c/shot_sphere.tres")
const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
const LOCK := 0.30
const VOLLEYS := [1.50, 1.66, 1.82]
const SPEED := 10.0
const LANE_GAP := 1.8
const DASH := 0.40
const PITCH := 0.76

var boss: Node3D
var launch_plane: Marker3D
var flight_height := 0.0
var paths: Array[MeshInstance3D] = []
var shots: Array[Node3D] = []
var starts: Array[Vector2] = []
var distances: Array[float] = []
var direction := Vector2.ZERO
var locked_point := Vector2.ZERO
var locked := false
var last_time := -1.0


func configure(model: Node3D) -> void:
	reset_preview()
	boss = model
	launch_plane = boss.get_node("Reference/LaunchPlane")
	if not shots.is_empty():
		return
	for lane in 3:
		var path := MeshInstance3D.new()
		path.name = "Warning%d" % lane
		path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color("8845cb") if lane == 1 else Color("ed7e24")
		mat.albedo_color.a = 0.78 if lane == 1 else 0.64
		path.material_override = mat
		path.hide()
		add_child(path)
		paths.append(path)
	for volley in 3:
		for lane in 3:
			var shot := (N if lane == 1 else Y).instantiate() as Node3D
			shot.name = "Volley%dLane%d" % [volley, lane]
			shot.hide()
			add_child(shot)
			shots.append(shot)


func _charge_tips(amount: float) -> void:
	if is_instance_valid(boss):
		for i in 3:
			boss.call("set_tip_charge", i, amount)


func reset_preview() -> void:
	_charge_tips(0.0)
	locked = false
	last_time = -1.0
	direction = Vector2.ZERO
	locked_point = Vector2.ZERO
	starts.clear()
	distances.clear()
	for shot in shots:
		shot.hide()
	for path in paths:
		path.hide()
		path.mesh = null


func sample(seconds: float, target_world: Vector3) -> void:
	if not is_instance_valid(boss):
		return
	if seconds < last_time:
		reset_preview()
	last_time = seconds
	if seconds < 0.0:
		return
	if seconds < LOCK:
		_charge_tips(lerpf(0.25, 1.0, seconds / LOCK))
		return
	if not locked:
		_charge_tips(0.0)
		_lock_paths(target_world)
	for path in paths:
		path.visible = seconds < VOLLEYS.back()
	for volley in 3:
		var travel: float = (seconds - VOLLEYS[volley]) * SPEED
		for lane in 3:
			var shot := shots[volley * 3 + lane]
			shot.visible = travel >= 0.0 and travel <= distances[lane]
			if shot.visible:
				var point := starts[lane] + direction * travel
				shot.global_position = Vector3(point.x, flight_height, point.y)


func _lock_paths(target_world: Vector3) -> void:
	locked = true
	var emitter := launch_plane.global_position
	var origin := Vector2(emitter.x, emitter.z)
	flight_height = emitter.y
	locked_point = Vector2(target_world.x, target_world.z)
	direction = origin.direction_to(locked_point)
	if direction.is_zero_approx():
		direction = Vector2.DOWN
	var across := Vector2(direction.y, -direction.x)
	# Both muzzle lead and wall retirement are display samples, independent of gameplay contacts.
	var muzzle_lead: float = launch_plane.get_meta("preview_muzzle_lead")
	var half_field := Vector2(Profiles.SIZES[3]) * 0.5 - Vector2.ONE * BODY.radius
	for lane in 3:
		var start := origin + direction * muzzle_lead + across * (lane - 1) * LANE_GAP
		var limit := INF
		for axis in 2:
			if not is_zero_approx(direction[axis]):
				var edge := signf(direction[axis]) * half_field[axis]
				limit = minf(limit, (edge - start[axis]) / direction[axis])
		starts.append(start)
		distances.append(limit)
		paths[lane].mesh = _make_warning(start, across, limit, lane == 1)


func _make_warning(start: Vector2, across: Vector2, distance: float, doubled: bool) -> ImmediateMesh:
	# Every pair of outside edges is exactly one shared projectile diameter apart.
	# At flight-plane height the lane has the same perspective and depth as its centres.
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius: float = BODY.radius
	var along := 0.0
	while along < distance:
		var near := start + direction * along
		var far := start + direction * minf(along + DASH, distance)
		if doubled:
			_strip(mesh, near, far, across, -radius, -radius * 0.44)
			_strip(mesh, near, far, across, radius * 0.44, radius)
		else:
			_strip(mesh, near, far, across, -radius, radius)
		along += PITCH
	mesh.surface_end()
	return mesh


func _strip(mesh: ImmediateMesh, near: Vector2, far: Vector2, across: Vector2,
		left: float, right: float) -> void:
	var a := near + across * left
	var b := near + across * right
	var c := far + across * right
	var d := far + across * left
	for p: Vector2 in [a, b, c, a, c, d]:
		mesh.surface_add_vertex(to_local(Vector3(p.x, flight_height, p.y)))
