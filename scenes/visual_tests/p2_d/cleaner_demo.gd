extends Node3D

const CLEANER := preload("res://assets/models/p2_c/cleaner.tscn")
const Mask := preload("res://assets/effects/p2_d/grid_mask.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const DASH_TIME := 0.18
const DASH_SPEED := 20.0
const DEATH_TIME := 0.72
const DEPART_TIME := 0.45
const ARRIVE_TIME := 0.55
const GRAPHITE := Color("#3c474a")
const PORCELAIN := Color("#dbdcd0")
const DASH_DIRECTIONS := [
	Vector3.FORWARD, Vector3.RIGHT, Vector3(0.8, 0, -0.6),
	Vector3.LEFT, Vector3.BACK, Vector3(0.6, 0, 0.8)
]
const AZIMUTHS := [0.0, -90.0, -53.13, -18.0, 168.0, -143.13]
const WALL_START := Vector3(4.5, 0, 6.8)
const WALL_END_Z := 7.98

enum State { IDLE, DASH, DYING, DEAD, DEPARTING, AWAIT_SWITCH, ARRIVING, AWAIT_READY }

var state := State.IDLE
var elapsed := 0.0
var basic := false
var control_ready := true
var simulated_alive := true
var craft: Node3D
var core: Node3D
var marker: Node3D
var parts: Array[MeshInstance3D] = []
var masks: Array = []
var streams: Array = []
var stream_sizes: Array[int] = []
var dash_origin := Vector3.ZERO
var direction := Vector3.FORWARD
var travel_limit := DASH_SPEED * DASH_TIME
var arrival := Vector3.ZERO
var death_events := 0


func _ready() -> void:
	craft = CLEANER.instantiate()
	craft.name = "ReferenceRoot"
	add_child(craft)
	for node in craft.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		parts.append(part)
		var mask = Mask.new()
		mask.bind(part)
		masks.append(mask)
	core = _build_core()
	craft.get_node("Center").add_child(core)
	marker = _build_marker()
	craft.add_child(marker)
	reset_demo()


func reset_demo(at := Vector3.ZERO, yaw := 0.0) -> void:
	_clear_streams()
	craft.position = at
	craft.rotation = Vector3(0, yaw, 0)
	craft.show()
	_restore_parts()
	core.hide()
	state = State.IDLE
	elapsed = 0.0
	control_ready = true
	simulated_alive = true


func set_diagnostics(enabled: bool) -> void:
	marker.visible = enabled


func set_basic(enabled: bool) -> void:
	basic = enabled


func prepare_dash(variant: int) -> void:
	if state != State.IDLE:
		return
	var index := clampi(variant, 0, DASH_DIRECTIONS.size() - 1)
	craft.rotation.y = deg_to_rad(AZIMUTHS[index])
	if index == 4:
		craft.position = WALL_START


func begin_dash(variant := 0) -> bool:
	if state != State.IDLE:
		return false
	var index := clampi(variant, 0, DASH_DIRECTIONS.size() - 1)
	prepare_dash(index)
	dash_origin = craft.position
	direction = DASH_DIRECTIONS[index]
	travel_limit = WALL_END_Z - WALL_START.z if index == 4 else DASH_SPEED * DASH_TIME
	elapsed = 0.0
	state = State.DASH
	_stream(&"extract", 20 if basic else 44, PORCELAIN, GRAPHITE, 0.078, 0.21, 23)
	_sample_dash()
	return true


# 由隔离驱动给出连续参考位置和实际经过的尾端，包括截断后停住的轨迹。
func reference_position(t: float) -> Vector3:
	return dash_origin + direction * minf(clampf(t, 0.0, DASH_TIME) * DASH_SPEED, travel_limit)


func _sample_dash() -> void:
	craft.position = reference_position(elapsed)
	var p := clampf(elapsed / DASH_TIME, 0.0, 1.0)
	if p >= 1.0:
		_restore_parts()
		core.hide()
		_clear_streams()
		state = State.IDLE
		return
	var amount := smoothstep(0.0, 0.2, p) * (1.0 - smoothstep(0.8, 1.0, p))
	# 壳先抽离；核心保留眼可跟踪的轴线与机首朝向。
	for i in parts.size():
		var shell := _is_shell(parts[i])
		masks[i].set_progress(clampf(amount * (1.22 if shell else 1.0), 0, 1))
	core.visible = p > 0.0
	core.scale = Vector3.ONE * lerpf(0.36, 1.0, amount)
	var head := (craft.get_node("Center") as Node3D).global_position
	var tail := to_global(reference_position(elapsed - 0.066) + Vector3.UP * 0.12)
	# 将末段的尾流收回实际位置，贴墙静止时不会继续越过该位置。
	streams[0].sample(p, tail.lerp(head, smoothstep(0.8, 1.0, p)), head)


func simulate_event(event: StringName) -> bool:
	if event == &"cleaner_death" and simulated_alive:
		_clear_streams()
		_restore_parts()
		core.hide()
		craft.show()
		simulated_alive = false
		control_ready = false
		death_events += 1
		state = State.DYING
		elapsed = 0.0
		_stream(&"dissolve", 10 if basic else 22, PORCELAIN, GRAPHITE, 0.083, 0.93, 39)
		_stream(&"dissolve", 10 if basic else 22, GRAPHITE, PORCELAIN, 0.069, 0.81, 71)
		_sample_death()
		return true
	return false


func begin_death() -> bool:
	return simulate_event(&"cleaner_death")


func _sample_death() -> void:
	var p := clampf(elapsed / DEATH_TIME, 0.0, 1.0)
	var split := smoothstep(0.08, 0.84, p)
	for i in parts.size():
		var part := parts[i]
		var center := part.mesh.get_aabb().get_center()
		var side := signf(center.x)
		var shell := _is_shell(part)
		var turn := (0.07 * sin(p * TAU * 3.0) * (1.0 - p) + split * 0.63) * (side if side else 0.35)
		var basis_twist := Basis(Vector3.BACK, turn) * Basis(Vector3.RIGHT, split * (-0.38 if shell else 0.30))
		var delta := Vector3(side * 0.53, 0.20 if shell else 0.07, signf(center.z) * 0.28) * split
		# 原 GLB 六个节点共享原点，绕各分件的自身几何中心翻离。
		part.transform = Transform3D(basis_twist, center - basis_twist * center + delta)
		masks[i].set_progress(smoothstep(0.17 if shell else 0.33, 0.81 if shell else 0.94, p))
	for i in streams.size():
		var side := -1 if i == 0 else 1
		var at := craft.to_global(Vector3(0.22 * side, 0.14, 0.08))
		if p < 0.10:
			streams[i].sample(1.0, at, at)
		else:
			streams[i].sample(clampf((p - 0.10) / 0.90, 0.0, 1.0), at, at)
	if p >= 1.0:
		craft.hide()
		state = State.DEAD
		_clear_streams()


func begin_region(target := Vector3(3.5, 0, -2.0)) -> bool:
	if state != State.IDLE:
		return false
	arrival = target
	control_ready = false
	state = State.DEPARTING
	elapsed = 0.0
	_stream(&"extract", 20 if basic else 44, PORCELAIN, GRAPHITE, 0.083, 0.26, 17)
	_sample_region()
	return true


func region_arrive() -> bool:
	if state != State.AWAIT_SWITCH:
		return false
	state = State.ARRIVING
	elapsed = 0.0
	craft.position = arrival
	_stream(&"reconstruct", 20 if basic else 44, GRAPHITE, PORCELAIN, 0.083, 1.04, 12)
	_sample_region()
	return true


func region_ready() -> bool:
	if state != State.AWAIT_READY:
		return false
	state = State.IDLE
	control_ready = true
	return true


func _sample_region() -> void:
	var depart := state == State.DEPARTING
	var p := clampf(elapsed / (DEPART_TIME if depart else ARRIVE_TIME), 0.0, 1.0)
	for mask in masks:
		mask.set_progress(smoothstep(0.06, 0.92, p) if depart else 1.0 - smoothstep(0.14, 0.96, p))
	var center := (craft.get_node("Center") as Node3D).global_position
	if depart:
		streams[0].sample(p, center, center + Vector3.UP * 1.14 * p)
	else:
		streams[0].sample(p, center + Vector3.UP, center)
	if p >= 1.0:
		_clear_streams()
		state = State.AWAIT_SWITCH if depart else State.AWAIT_READY
		if not depart:
			_restore_parts()


func advance(delta: float) -> void:
	if active_effects() == 0:
		return
	elapsed += maxf(0.0, delta)
	match state:
		State.DASH: _sample_dash()
		State.DYING: _sample_death()
		State.DEPARTING, State.ARRIVING: _sample_region()


func _stream(kind: StringName, count: int, a: Color, b: Color, size: float, spread: float, seed_value: int) -> void:
	var stream = Fragments.new()
	add_child(stream)
	stream.configure(kind, count, a, b, size, spread, seed_value)
	streams.append(stream)
	stream_sizes.append(count)


func _clear_streams() -> void:
	for stream in streams:
		stream.free()
	streams.clear()
	stream_sizes.clear()


func _restore_parts() -> void:
	for i in parts.size():
		parts[i].transform = Transform3D.IDENTITY
		masks[i].restore()


func _is_shell(part: MeshInstance3D) -> bool:
	return part.name == &"NoseCap" or str(part.name).begins_with("Shell")


func active_effects() -> int:
	return 1 if state in [State.DASH, State.DYING, State.DEPARTING, State.ARRIVING] else 0


func configured_particles() -> int:
	var count := 0
	for n in stream_sizes:
		count += n
	return count


func _build_core() -> Node3D:
	var node := Node3D.new()
	node.name = "DataCore"
	# 双层菱形切面保留前尖/宽尾，用灰黑底面衬出浅色脊线。
	for layer in 2:
		var radius := 0.23 if layer == 0 else 0.115
		var length := 0.34 if layer == 0 else 0.28
		var points := [Vector3(0, 0, -length), Vector3(radius, 0, 0.10),
			Vector3(0, 0, 0.19), Vector3(-radius, 0, 0.10)]
		var mesh := ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = GRAPHITE if layer == 0 else PORCELAIN
		mat.roughness = 0.62
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
		for i in 4:
			var apex := Vector3(0, 0.10, -0.04)
			var b: Vector3 = points[i]
			var c: Vector3 = points[(i + 1) % 4]
			var normal := (c-apex).cross(b-apex).normalized()
			for vertex: Vector3 in [apex, b, c]:
				mesh.surface_set_normal(normal)
				mesh.surface_add_vertex(vertex)
		mesh.surface_end()
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.position.y = layer * 0.047
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(instance)
	return node


func _build_marker() -> Node3D:
	var marker_mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#317369")
	marker_mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for i in 40:
		for endpoint in [i, i + 1]:
			var angle: float = endpoint * TAU / 40.0
			marker_mesh.surface_add_vertex(Vector3(0.43 * cos(angle), 0.017, 0.43 * sin(angle)))
	marker_mesh.surface_add_vertex(Vector3(0, 0.025, -0.43))
	marker_mesh.surface_add_vertex(Vector3(0, 0.025, -0.62))
	marker_mesh.surface_end()
	var instance := MeshInstance3D.new()
	instance.name = "ReferenceDiagnostic"
	instance.mesh = marker_mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.hide()
	return instance
