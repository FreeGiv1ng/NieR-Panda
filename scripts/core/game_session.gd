extends Node3D

const RoomSpec := preload("res://scripts/world/room_spec.gd")
const WorldRoom := preload("res://scripts/world/world_room.gd")
const CombatWorld := preload("res://scripts/combat/combat_world.gd")
const CombatTuning := preload("res://scripts/combat/tuning.gd")
const SharedEnergy := preload("res://scripts/combat/shared_energy.gd")
const Cleaner := preload("res://scripts/player/cleaner.gd")
const PulseView := preload("res://scripts/player/pulse_view.gd")
const InfectionWorld := preload("res://scripts/world/infection_world.gd")
const InfectionView := preload("res://scripts/world/infection_view.gd")
const RoomMission := preload("res://scripts/combat/room_mission.gd")
const Deployment := preload("res://scripts/enemies/deployment.gd")
const PandaCore := preload("res://scripts/combat/panda_core.gd")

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
var room_factory: Callable
var capacity_content_enabled := true
var side_capacity := false
var implicit_checkpoint_skips := false
var _room: Node3D
var _seed := 0
var _generation := 0
var _sequence := 0
var _physics_step := 0
var _logic_seconds := 0.0
var _last_step_start := 0.0
var _last_step_duration := 0.0
var _transitioning := false
var suspended := false
var combat: CombatWorld
var resources: SharedEnergy
var grid: InfectionWorld
var infection_view: InfectionView
var mission: RoomMission
var deployment: Deployment
var boss: PandaCore
var last_view_usec := 0
var last_enemy_view_usec := 0
var _paid_pulse := Vector3.INF
# Optional extra veto for isolated P3-C fixtures. Every grant still pays
# from this generation's real balance inside the validated spawn transaction.
var shot_permit: Callable
var _next_shot := 0.0
var _player: Cleaner


func _ready() -> void:
	set_physics_process(active())


func active() -> bool:
	return _room != null


func prepare_room(spec: RoomSpec) -> Node3D:
	return room_factory.call(spec) if room_factory.is_valid() else WorldRoom.create(spec)


func start(spec: RoomSpec, seed_value: int, world_state: InfectionWorld = null) -> bool:
	if not is_inside_tree() or _transitioning or active() or spec == null or not spec.is_valid():
		return false
	_transitioning = true
	var started := _begin(spec.duplicate() as RoomSpec, seed_value, world_state)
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


func replace_room(spec: RoomSpec, seed_value: int, world_state: InfectionWorld,
		hp: int, maximum: int, energy: float, spawn: Vector3, prepared: Node3D = null) -> bool:
	if _transitioning or not is_inside_tree() or world_state == null or spec == null or not spec.is_valid():
		return false
	if maximum not in [5, 6] or hp < 1 or hp > maximum or not is_finite(energy) or energy < 0 or energy > CombatTuning.ENERGY_MAX or not spawn.is_finite():
		return false
	# Prepare the replacement before giving up the last working room. _begin has
	# no fallible load after this point and publishes only fully initialized state.
	if prepared == null:
		prepared = prepare_room(spec)
	if prepared == null:
		return false
	_transitioning = true
	if active():
		_release()
	var ok := _begin(spec, seed_value, world_state, prepared, hp, maximum, energy, spawn)
	_transitioning = false
	return ok


func suspend_controls(value: bool) -> void:
	suspended = value
	if active():
		_player.suspend_controls(value)
		set_physics_process(not value and not combat.failed and mission.status != "failure")


func _begin(spec: RoomSpec, seed_value: int, world_state: InfectionWorld = null,
		prepared: Node3D = null, hp := CombatTuning.BASE_HP, maximum := CombatTuning.BASE_HP,
		initial_energy := CombatTuning.ENERGY_MAX, spawn := Vector3.INF) -> bool:
	var candidate := prepared if prepared != null else prepare_room(spec)
	if candidate == null:
		return false
	_spec = spec
	_seed = seed_value
	_generation += 1
	_sequence = 0
	_room = candidate
	add_child(_room)
	_player = _room.get_node("Cleaner")
	if spawn.is_finite():
		_player.position = spawn
	_player.set_physics_process(false)
	grid = world_state if world_state != null else InfectionWorld.new()
	grid.capacity_content_enabled = capacity_content_enabled
	grid.implicit_checkpoint_skips = implicit_checkpoint_skips
	grid.set_capacity_layout(side_capacity)
	mission = RoomMission.new(str(spec.card), grid, 0.0)
	_player.ordinary_response = _floor_response
	combat = CombatWorld.new()
	resources = SharedEnergy.new(get_instance_id(), _generation)
	resources.energy = initial_energy
	combat.set_life(hp, maximum)
	combat.resources = resources
	combat.mission = mission
	combat.name = "Combat"
	_room.add_child(combat)
	combat.set_room_walls(_room)
	infection_view = InfectionView.new()
	infection_view.name = "Infection"
	_room.add_child(infection_view)
	infection_view.setup(grid, str(spec.card))
	_sync_view(0.0)
	suspended = false
	set_physics_process(true)
	_publish(&"room_ready")
	_publish(&"session_ready")
	return true


# Walk between adjacent frames without replacing the body, account, projectiles,
# input or clock. A deployed encounter can only be unloaded after success.
func enter_frame(spec: RoomSpec, offset: Vector3) -> bool:
	if not active() or _transitioning or suspended or boss != null or not _room.has_method("reframe"):
		return false
	if combat.failed or mission.status == "failure" or (deployment != null and mission.status != "success"):
		return false
	if deployment != null:
		combat.enemy_clock = null
		deployment.close(_logic_seconds)
		deployment = null
	_spec = spec
	_room.reframe(spec, offset)
	_player.reframe(offset)
	mission = RoomMission.new(str(spec.card), grid, _logic_seconds)
	combat.enter_frame(mission, offset)
	combat.set_room_walls(_room)
	infection_view.setup(grid, str(spec.card))
	for effect in _room.get_children():
		if effect is PulseView:
			effect.position += offset
	_publish(&"frame_entered")
	return true


func _release() -> void:
	set_physics_process(false)
	_publish(&"cleanup_started")
	boss = null
	if deployment != null:
		combat.enemy_clock = null
		deployment.close(_logic_seconds)
		deployment = null
	shot_permit = Callable()
	_next_shot = 0.0
	combat.clear_combat("session_exit", _logic_seconds)
	resources.close(combat.failed_at if combat.failed else _logic_seconds)
	resources = null
	combat = null
	mission = null
	grid = null
	infection_view = null
	_paid_pulse = Vector3.INF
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


func deploy_enemies(initial: Array, protections: Dictionary = {}, sources: Dictionary = {},
		room_budget: int = 2) -> bool:
	if not active() or deployment != null or mission.roster_sealed or mission.status != "active" or room_budget < 0:
		return false
	var candidate := Deployment.new()
	candidate.setup(self, room_budget)
	if not candidate.install(initial, protections, sources):
		candidate.close(_logic_seconds)
		return false
	deployment = candidate
	combat.enemy_clock = self
	return true


func next_enemy_action() -> float:
	if deployment == null or combat.failed or mission.status != "active":
		return INF
	var due := float(deployment.next_due())
	if boss != null:
		due = minf(due,boss.next_fire)
	for actor in deployment.actors.values():
		if combat.targets[actor.key].hp > 0:
			due = minf(due, actor.next_fire)
	return due


func start_boss() -> bool:
	if card != &"B" or boss != null or not grid.access_ready("B") or not deploy_enemies([]):
		return false
	boss = PandaCore.new()
	boss.start(self)
	return true


# Only guaranteed survivors can contribute new contacts before a group is
# settled. Actual damage, death and terminal decisions belong to CombatWorld.
func surviving_emitters(at: float, hp_after: Dictionary) -> Array:
	var emitters := []
	if boss != null and boss.next_fire == at and boss.can_emit(hp_after.get(boss.key,combat.targets[boss.key].hp)):
		emitters.append(boss)
	for actor in deployment.actors.values():
		if actor.next_fire == at and hp_after.get(actor.key, combat.targets[actor.key].hp) > 0:
			emitters.append(actor)
	return emitters


func dispatch_enemy_action(at: float, point: Vector3, end: float) -> void:
	var previous: int = deployment.actors.size()
	deployment.advance(at, point)
	var actors: Array = deployment.actors.values()
	if actors.size() > previous:
		for i in range(previous, actors.size()):
			var actor = actors[i]
			combat.targets[actor.key].active_from = at
			if end > at:
				actor.plan_motion(end - at, point)
		# At this instant a live player shot may overlap a newborn. Let
		# combat collect those contacts before any due volley can commit.
		return
	for actor in actors:
		if combat.targets[actor.key].hp > 0 and actor.next_fire <= at:
			actor.fire(at, point)
	if boss != null and boss.next_fire <= at:
		boss.fire(at,point)


func _physics_process(delta: float) -> void:
	if suspended or not active() or combat.failed or mission.status == "failure":
		return
	if boss != null and boss.victory_earned():
		return
	_transitioning = true
	_last_step_start = _logic_seconds
	_last_step_duration = delta
	_physics_step += 1
	_paid_pulse = Vector3.INF
	combat.settle_before_requests(_last_step_start)
	if not combat.failed and mission.status != "failure":
		_arbitrate(_last_step_start)
		_player.advance_motion(delta, _last_step_start)
		if deployment != null and mission.status == "active":
			for actor in deployment.actors.values():
				if combat.targets[actor.key].hp > 0:
					actor.plan_motion(delta, _player.motion_path.front().from)
	combat.step(_last_step_start, delta, _player.motion_path)
	var won := boss != null and boss.victory_earned()
	if combat.failed or mission.status == "failure" or won:
		var ended := combat.failed_at if combat.failed else mission.terminal_at
		_last_step_duration = clampf(ended - _last_step_start, 0.0, delta)
		_player.stop_at_combat_end(_last_step_duration / delta)
		resources.close(ended)
		set_physics_process(false)
	else:
		resources.advance_to(combat.settled_until(_last_step_start + delta))
	_logic_seconds = _last_step_start + _last_step_duration
	if combat.failed:
		_logic_seconds = combat.failed_at
	elif mission.status == "failure" or won:
		_logic_seconds = mission.terminal_at
	last_enemy_view_usec = 0
	if deployment != null:
		var enemy_view_start := Time.get_ticks_usec()
		deployment.sync_views(_logic_seconds)
		for actor in deployment.actors.values():
			actor.sync(_logic_seconds)
		last_enemy_view_usec = Time.get_ticks_usec() - enemy_view_start
	_sync_view(_logic_seconds)
	_transitioning = false


func _sync_view(at: float) -> void:
	var start_usec := Time.get_ticks_usec()
	infection_view.sync(at, mission.integrity, mission.status, _player.position, mission.supply_active, mission.guard_running())
	last_view_usec = Time.get_ticks_usec() - start_usec


func _floor_response(point: Vector3) -> float:
	# The paid pulse is at the motion origin. Every cell touching a sample
	# within this inner disk has its center inside the pulse, even at a corner.
	# R3's dynamic zones are ordinary. Re-infection cannot add inertia here.
	if _paid_pulse.is_finite() and point.distance_to(_paid_pulse) <= CombatTuning.PULSE_RADIUS - sqrt(0.5):
		return 1.0
	return 0.45 if grid.floor_at(str(card), point) & InfectionWorld.INERTIA else 1.0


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
			_paid_pulse = _player.global_position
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
