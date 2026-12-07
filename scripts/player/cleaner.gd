extends CharacterBody3D

# All movement units are world cells and seconds. The body retains its ground
# root; only the original packaged model turns towards the logical direction.
@export var max_speed := 7.5
@export var acceleration := 48.0
@export var deceleration := 56.0
@export_range(0.05, 1.0) var movement_radius := 0.43:
	set(value):
		movement_radius = value
		if is_node_ready():
			($MovementShape.shape as SphereShape3D).radius = value

var motion_velocity := Vector3.ZERO
var move_direction := Vector3.ZERO
var aim_direction := Vector3.FORWARD
var aim_point := Vector3.ZERO
var pointer_position := Vector2.ZERO
var pointer_valid := false
var primary_held := false
var dash_until := -1.0
var dash_direction := Vector3.ZERO
# PF-006 A is the accepted release. Other values belong to the historical lab.
var dash_end_mode := 0
var ordinary_response: Callable
var response_scale := 1.0
var contacts: Array[KinematicCollision3D] = []
# Fractions of the last physical interval in traversal order, including rests.
var motion_path: Array[Dictionary] = []

const FLOOR_PLANE := Plane(Vector3.UP, 0.0)
const MODEL_TURN_RATE := 12.0
const CENTER_EPSILON := 0.0001
const T := preload("res://scripts/combat/tuning.gd")
const DashEffect := preload("res://scripts/player/dash_effect.gd")
const TRANSITION_SECONDS := 0.08

var _keys := {}
var _movement := Vector2.ZERO
var _pointer_inside := false
var _primary_down := false
var _dash_down := false
var _pulse_down := false
var _dash_headings: Array[Vector3] = []
var _pulse_presses := 0
var _dashing := false
var _pre_dash_velocity := Vector3.ZERO
var _discard_exit_velocity := false
var _transition_left := 0.0
var _effect: DashEffect
var _focused := false
var _mouse_in_window := false
var _replay := false
var _hiding_cursor := false
var _defeated := false
var _controls_suspended := false

@onready var _model: Node3D = $Model
@onready var _reticle: Node2D = $AimReticle


func _ready() -> void:
	($MovementShape.shape as SphereShape3D).radius = movement_radius
	var window := get_window()
	window.focus_exited.connect(_set_focus.bind(false))
	window.focus_entered.connect(_set_focus.bind(true))
	window.mouse_exited.connect(_leave_window)
	window.mouse_entered.connect(_enter_window)
	window.size_changed.connect(_sample_pointer)
	_set_focus(window.has_focus())


func _set_focus(focused: bool) -> void:
	_focused = focused
	if _replay or _defeated:
		return
	if focused:
		_sample_pointer()
	else:
		_clear_input()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_set_focus(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_set_focus(get_window().has_focus())


func _sample_pointer() -> void:
	if not _controls_suspended and not _replay and _focused:
		var window := get_window()
		var point := window.get_mouse_position()
		var client_point := window.get_final_transform() * point
		_mouse_in_window = Rect2(Vector2.ZERO, window.size).has_point(client_point)
		_set_pointer(point, _mouse_in_window)


func _enter_window() -> void:
	_mouse_in_window = true
	if not _controls_suspended and not _replay and _focused:
		_set_pointer(get_viewport().get_mouse_position(), true)


func _leave_window() -> void:
	_mouse_in_window = false
	if not _replay:
		_set_pointer(pointer_position, false)


func _input(event: InputEvent) -> void:
	if _controls_suspended or _replay or _defeated or not _focused or not is_node_ready():
		return
	if event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_SPACE:
			_set_dash(event.pressed)
		elif key in [KEY_A, KEY_D, KEY_W, KEY_S]:
			if event.pressed:
				_keys[key] = true
			else:
				_keys.erase(key)
			_movement = Vector2(int(_keys.has(KEY_D)) - int(_keys.has(KEY_A)),
					int(_keys.has(KEY_S)) - int(_keys.has(KEY_W)))
	elif event is InputEventMouseMotion:
		_set_pointer(event.position, _mouse_in_window)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_set_pointer(event.position, _mouse_in_window)
		if event.button_index == MOUSE_BUTTON_LEFT:
			_set_primary(event.pressed)
		else:
			_set_pulse(event.pressed)


# The replay owns samples until explicitly disabled. It uses the same
# projection, legal press transition and real physics tick as window input.
func set_replay_enabled(enabled: bool) -> void:
	_clear_input()
	_replay = enabled
	if not enabled:
		_sample_pointer()


func set_replay_input(move_xz: Vector2, pointer_logical: Vector2,
		pointer_inside: bool = true, primary_down: bool = false,
		dash_down: bool = false, pulse_down: bool = false) -> void:
	if _controls_suspended or not _replay or _defeated:
		return
	_movement = move_xz if move_xz.is_finite() else Vector2.ZERO
	_set_pointer(pointer_logical, pointer_inside)
	_set_primary(primary_down)
	_set_dash(dash_down)
	_set_pulse(pulse_down)


func _set_dash(pressed: bool) -> void:
	if pressed and not _dash_down:
		_dash_headings.append(dash_heading())
	_dash_down = pressed


func _set_pulse(pressed: bool) -> void:
	if pressed and not _pulse_down and pointer_valid:
		_pulse_presses += 1
	_pulse_down = pressed


func take_ability_presses() -> Dictionary:
	var requests := {"dash": _dash_headings.size(), "dash_headings": _dash_headings, "pulse": _pulse_presses}
	_dash_headings = []
	_pulse_presses = 0
	return requests


func dash_heading() -> Vector3:
	var move := Vector3(_movement.x, 0, _movement.y).normalized()
	if move != Vector3.ZERO:
		return move
	return aim_direction if pointer_valid else Vector3.ZERO


func begin_dash(at: float, heading: Vector3) -> void:
	if _defeated or _dashing or not heading.is_finite() or heading.is_zero_approx():
		return
	dash_direction = heading.normalized()
	dash_until = at + T.DASH_DURATION
	_dashing = true
	_discard_exit_velocity = false
	_transition_left = 0.0
	_pre_dash_velocity = velocity.limit_length(max_speed)
	if _effect == null:
		_effect = DashEffect.new()
		_model.add_child(_effect)
		_effect.bind(_model)
	_effect.start(global_position, at)


func _set_primary(pressed: bool) -> void:
	if pressed and not _primary_down:
		primary_held = pointer_valid
	elif not pressed:
		primary_held = false
	_primary_down = pressed


func suspend_controls(value: bool) -> void:
	_controls_suspended = value
	_clear_input()
	if not value:
		_sample_pointer()


func _clear_input() -> void:
	_keys.clear()
	_movement = Vector2.ZERO
	move_direction = Vector3.ZERO
	velocity = Vector3.ZERO
	motion_velocity = Vector3.ZERO
	_primary_down = false
	primary_held = false
	_dash_down = false
	_pulse_down = false
	_dash_headings.clear()
	_pulse_presses = 0
	_discard_exit_velocity = true
	_transition_left = 0.0
	_set_pointer(pointer_position, false)


func _physics_process(delta: float) -> void:
	advance_motion(delta)


func advance_motion(delta: float, start_clock := 0.0) -> void:
	if delta <= 0.0:
		return
	var start := global_position
	contacts.clear()
	motion_path.clear()
	move_direction = Vector3(_movement.x, 0.0, _movement.y).normalized()
	var fast_time := clampf(dash_until - start_clock, 0.0, delta) if _dashing else 0.0
	if fast_time > 0.0:
		velocity = dash_direction * T.DASH_SPEED
		_sweep(fast_time, 0.0, fast_time / delta)
		_effect.sample(start_clock, delta, motion_path, T.DASH_DURATION)
	if _dashing and start_clock + delta >= dash_until - 1e-12:
		_finish_dash()
	var ordinary_time := delta - fast_time
	if ordinary_time > 0.0:
		response_scale = ordinary_response.call(global_position) if ordinary_response.is_valid() else 1.0
		var desired := move_direction * max_speed
		if _transition_left > 0.0:
			velocity = velocity.lerp(desired, minf(1.0, ordinary_time / _transition_left))
			_transition_left = maxf(0.0, _transition_left - ordinary_time)
		else:
			var rate := deceleration if move_direction == Vector3.ZERO else acceleration
			velocity = velocity.move_toward(desired, rate * response_scale * ordinary_time)
		_sweep(ordinary_time, fast_time / delta, 1.0)
	motion_velocity = (global_position - start) / delta
	# A stationary mouse still describes a different direction after movement.
	_update_aim()
	var yaw := atan2(-aim_direction.x, -aim_direction.z)
	_model.rotation.y = rotate_toward(_model.rotation.y, yaw, MODEL_TURN_RATE * delta)


func _finish_dash() -> void:
	_dashing = false
	_effect.finish()
	if _discard_exit_velocity or dash_end_mode == 0:
		velocity = Vector3.ZERO
	elif dash_end_mode == 1:
		velocity = _pre_dash_velocity
		for hit in contacts:
			var normal := hit.get_normal()
			normal.y = 0.0
			if velocity.dot(normal) < 0.0:
				velocity = velocity.slide(normal.normalized())
	else:
		velocity = velocity.limit_length(max_speed)
		_transition_left = TRANSITION_SECONDS


func _sweep(delta: float, interval_start: float, interval_end: float) -> void:
	var remaining := velocity * delta
	var cursor := 0.0
	var first_segment := motion_path.size()
	for iteration in 4:
		if remaining.length_squared() < 1e-12:
			break
		# The backend brackets a time of impact. Sample a little beyond the
		# intended segment so a face at the very end is also returned. Only
		# the requested displacement can be consumed below.
		var hit := move_and_collide(remaining + remaining.normalized() * 0.02, true)
		var before := global_position
		if hit == null:
			global_position += remaining
			_record_segment(cursor, 1.0, before)
			cursor = 1.0
			break
		var normal := hit.get_normal()
		normal.y = 0.0
		normal = normal.normalized()
		var approach := -remaining.dot(normal)
		if approach <= 0.0000001:
			# A parallel or separating contact does not determine a plane
			# crossing. Let the physics engine clip this exceptional segment.
			move_and_collide(remaining)
			var travelled := clampf((global_position - before).dot(remaining) / remaining.length_squared(), 0.0, 1.0)
			var stop_fraction := lerpf(cursor, 1.0, travelled)
			_record_segment(cursor, stop_fraction, before)
			cursor = stop_fraction
			break
		var center: Vector3 = $MovementShape.global_position
		var clearance := (center - hit.get_position()).dot(normal) - movement_radius - safe_margin
		var fraction := clampf(clearance / approach, 0.0, 1.0)
		global_position += remaining * fraction
		var reached := lerpf(cursor, 1.0, fraction)
		_record_segment(cursor, reached, before)
		cursor = reached
		if fraction >= 1.0:
			break
		contacts.append(hit)
		if velocity.dot(normal) < 0.0:
			velocity = velocity.slide(normal)
		remaining = (remaining * (1.0 - fraction)).slide(normal)
	_record_segment(cursor, 1.0, global_position)
	if interval_start != 0.0 or interval_end != 1.0:
		for i in range(first_segment, motion_path.size()):
			var segment := motion_path[i]
			segment.t0 = lerpf(interval_start, interval_end, segment.t0)
			segment.t1 = lerpf(interval_start, interval_end, segment.t1)


func _record_segment(t0: float, t1: float, from: Vector3) -> void:
	if t1 > t0:
		motion_path.append({"t0": t0, "t1": t1, "from": from, "to": global_position})


func stop_at_defeat(fraction: float) -> void:
	stop_at_combat_end(fraction)


func stop_at_combat_end(fraction: float) -> void:
	for i in motion_path.size():
		var segment := motion_path[i]
		if fraction <= segment.t1:
			global_position = segment.from.lerp(segment.to, clampf(
					(fraction - segment.t0) / (segment.t1 - segment.t0), 0.0, 1.0))
			segment.to = global_position
			segment.t1 = fraction
			motion_path.resize(i + 1)
			break
	_defeated = true
	_dashing = false
	dash_until = -1.0
	dash_direction = Vector3.ZERO
	if _effect != null:
		_effect.finish()
	_clear_input()


func logical_muzzle(height: float) -> Vector3:
	var anchor: Vector3 = $Model/Muzzle.position
	var shot_basis := Basis.looking_at(aim_direction)
	var muzzle := global_position + shot_basis * anchor
	muzzle.y = global_position.y + height
	return muzzle


func reframe(offset: Vector3) -> void:
	position += offset
	aim_point += offset
	for segment in motion_path:
		segment.from += offset
		segment.to += offset
	if _effect != null:
		_effect.reframe(offset)


func _set_pointer(point: Vector2, inside: bool) -> void:
	# Window stretch has already mapped events into viewport pixels, including
	# positions outside the 16:9 rectangle. Camera3D uses those same pixels.
	pointer_position = point
	_pointer_inside = inside
	_update_aim()


func _update_aim() -> void:
	pointer_valid = false
	if not is_inside_tree() or _reticle == null:
		return
	if not _defeated and _pointer_inside and pointer_position.is_finite() and get_viewport().get_visible_rect().has_point(pointer_position):
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var hit = FLOOR_PLANE.intersects_ray(camera.project_ray_origin(pointer_position),
					camera.project_ray_normal(pointer_position))
			if hit != null:
				var direction: Vector3 = hit - global_position
				direction.y = 0.0
				if direction.is_finite() and direction.length_squared() > CENTER_EPSILON * CENTER_EPSILON:
					aim_point = hit
					aim_direction = direction.normalized()
					pointer_valid = true
	if not pointer_valid:
		primary_held = false
	_reticle.visible = pointer_valid
	if pointer_valid:
		_reticle.position = pointer_position.round()
	var hide_cursor := pointer_valid and not _replay
	if _hiding_cursor != hide_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if hide_cursor else Input.MOUSE_MODE_VISIBLE
		_hiding_cursor = hide_cursor


func _exit_tree() -> void:
	if _hiding_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
