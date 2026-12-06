extends Node3D

const RoomSpec := preload("res://scripts/world/room_spec.gd")
const WorldRoom := preload("res://scripts/world/world_room.gd")
const CombatWorld := preload("res://scripts/combat/combat_world.gd")
const CombatTuning := preload("res://scripts/combat/tuning.gd")
const SharedEnergy := preload("res://scripts/combat/shared_energy.gd")
const Cleaner := preload("res://scripts/player/cleaner.gd")

# The sender plus generation identifies one run. Sequence orders observations
# at the same instant; it is never a priority for gameplay decisions.
signal lifecycle(kind: StringName, session_id: int, generation: int, sequence: int,
		physics_step: int, logic_seconds: float)

var room: Node3D:
	get:
		return _room
var physics_step: int:
	get:
		return _physics_step
var logic_seconds: float:
	get:
		return _logic_seconds
var generation: int:
	get:
		return _generation
var initial_seed: int:
	get:
		return _seed
var card: StringName:
	get:
		return _spec.card if _spec != null else &""

var _spec: RoomSpec
var _room: Node3D
var _seed := 0
var _generation := 0
var _sequence := 0
var _physics_step := 0
var _logic_seconds := 0.0
var _last_step_start := 0.0
var _last_step_duration := 0.0
var _transitioning := false
var combat: CombatWorld
var resources: SharedEnergy
# Optional extra veto for isolated P3-C fixtures. Every grant still pays
# from this generation's real balance inside the validated spawn transaction.
var shot_permit: Callable
var _next_shot := 0.0
var _player: Cleaner


func _ready() -> void:
	set_physics_process(active())


func active() -> bool:
	return _room != null


func start(spec: RoomSpec, seed_value: int) -> bool:
	if not is_inside_tree() or _transitioning or active() or spec == null or not spec.is_valid():
		return false
	_transitioning = true
	var started := _begin(spec.duplicate() as RoomSpec, seed_value)
	_transitioning = false
	return started


func stop() -> void:
	if not active() or _transitioning:
		return
	_transitioning = true
	_release()
	_transitioning = false


# A test fixture can rebuild precisely the configuration it started with.
func reset_for_test() -> bool:
	if not active() or _transitioning:
		return false
	_transitioning = true
	var spec := _spec
	var seed_value := _seed
	_release()
	var started := _begin(spec, seed_value)
	if started:
		_publish(&"reset_completed")
	_transitioning = false
	return started


func _begin(spec: RoomSpec, seed_value: int) -> bool:
	var candidate := WorldRoom.create(spec)
	if candidate == null:
		return false
	_spec = spec
	_seed = seed_value
	_generation += 1
	_sequence = 0
	_room = candidate
	add_child(_room)
	_player = _room.get_node("Cleaner")
	_player.set_physics_process(false)
	combat = CombatWorld.new()
	resources = SharedEnergy.new(get_instance_id(), _generation)
	combat.resources = resources
	combat.name = "Combat"
	_room.add_child(combat)
	combat.set_room_walls(_room)
	set_physics_process(true)
	_publish(&"room_ready")
	_publish(&"session_ready")
	return true


func _release() -> void:
	set_physics_process(false)
	_publish(&"cleanup_started")
	shot_permit = Callable()
	_next_shot = 0.0
	combat.clear_combat("session_exit", _logic_seconds)
	resources.close(combat.failed_at if combat.failed else _logic_seconds)
	resources = null
	combat = null
	_player = null
	_room.free()
	_room = null
	_spec = null
	_seed = 0
	_physics_step = 0
	_logic_seconds = 0.0
	_last_step_start = 0.0
	_last_step_duration = 0.0


func _exit_tree() -> void:
	stop()


func _physics_process(delta: float) -> void:
	if not active() or combat.failed:
		return
	_transitioning = true
	_last_step_start = _logic_seconds
	_last_step_duration = delta
	_physics_step += 1
	combat.settle_before_requests(_last_step_start)
	if not combat.failed:
		_arbitrate(_last_step_start)
		_player.advance_motion(delta, _last_step_start)
	combat.step(_last_step_start, delta, _player.motion_path)
	if combat.failed:
		_last_step_duration = clampf(combat.failed_at - _last_step_start, 0.0, delta)
		_player.stop_at_defeat(_last_step_duration / delta)
		resources.close(combat.failed_at)
		set_physics_process(false)
	else:
		resources.advance_to(combat.settled_until(_last_step_start + delta))
	_logic_seconds = combat.failed_at if combat.failed else _last_step_start + _last_step_duration
	_transitioning = false


func _arbitrate(now: float) -> void:
	var frontier := combat.settled_until(now)
	resources.set_attack(now, _player.primary_held and _player.pointer_valid, frontier)
	var requests := _player.take_ability_presses()
	for heading: Vector3 in requests.dash_headings:
		var reason := ""
		if now + 1e-12 < _player.dash_until:
			reason = "executing"
		elif heading.is_zero_approx():
			reason = "direction"
		if resources.request("dash", now, reason, frontier):
			_player.begin_dash(now, heading)
			combat.dash_from = now
			combat.dash_until = _player.dash_until
	for i in int(requests.pulse):
		if resources.request("pulse", now, "", frontier):
			combat.request_pulse(now, _player.global_position)
	if not resources.attacking or now + 1e-12 < _next_shot or not _player.aim_point.is_finite():
		return
	var origin := _player.logical_muzzle(CombatTuning.SHOT_HEIGHT)
	if combat.spawn_paid_player(origin, _player.aim_direction, now, _pay_shot.bind(now, frontier)) > 0:
		_next_shot = now + CombatTuning.SHOT_INTERVAL


func _pay_shot(now: float, frontier: float) -> bool:
	var reason := ""
	if resources.energy + 1e-12 >= CombatTuning.SHOT_COST and shot_permit.is_valid() and not shot_permit.call(now):
		reason = "permit"
	return resources.request("shot", now, reason, frontier)


# Boundary lifecycle events use logic_seconds. Later geometry can express a
# measured offset in the last physics interval without snapping it to a tick.
func last_step_time(offset_seconds: float) -> float:
	if _physics_step == 0 or not is_finite(offset_seconds) or offset_seconds < 0.0:
		return NAN
	if offset_seconds > _last_step_duration:
		return NAN
	return _last_step_start + offset_seconds


func _publish(kind: StringName) -> void:
	_sequence += 1
	lifecycle.emit(kind, get_instance_id(), _generation, _sequence, _physics_step, _logic_seconds)
