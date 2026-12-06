extends SceneTree

const MAIN := preload("res://main.tscn")
const GameSession := preload("res://scripts/core/game_session.gd")
const RoomSpec := preload("res://scripts/world/room_spec.gd")

var checks: Array[Dictionary] = []
var failures: Array[String] = []
var events: Array[Dictionary] = []
var sources: Array[int] = []
var trace: Array[Dictionary] = []
var display_frames := 0
var counts := {}


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, label: String) -> void:
	checks.append({"assertion": label, "passed": condition})
	if not condition:
		failures.append(label)


func observe(kind: StringName, source: int, generation: int, sequence: int,
		step: int, seconds: float) -> void:
	sources.append(source)
	events.append({"kind": kind, "generation": generation, "sequence": sequence,
			"step": step, "seconds": seconds})


func run() -> void:
	var baseline_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var main := MAIN.instantiate()
	var session: GameSession = main.get_node("Session")
	main.initial_seed = 31415
	session.lifecycle.connect(observe)
	root.add_child(main)
	check(root.content_scale_size == Vector2i(1920, 1080)
			and root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT
			and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP
			and root.msaa_3d == Viewport.MSAA_4X, "07 formal 1080p fixed-aspect viewport with 4x MSAA")
	check(session.active() and session.card == &"R1", "07 default M session started by Main")
	check(session.room.has_node("Cleaner") and session.room.has_node("Camera3D"),
			"07 expected formal visual roots")
	var unexpected: Array[String] = []
	var player := session.room.get_node("Cleaner") as CharacterBody3D
	var reticle := player.get_node("AimReticle")
	var vitals := main.get_node("Vitals")
	var recovery_ui := main.get_node("RecoveryUI")
	check(recovery_ui.get_script() == preload("res://scripts/ui/recovery_ui.gd") and recovery_ui.flow.session == session,
			"07 active recovery interface is bound to this session")
	check(vitals.get_script() == preload("res://scripts/player/vitals.gd") and vitals.session == session,
			"07 HUD reads the active session's actual health and energy")
	var bodies := [player, session.room.get_node("WallBarrier"), session.room.get_node("GateBarrier")]
	check(bodies[1] is StaticBody3D and bodies[2] is StaticBody3D,
			"07 active player and static wall/gate bodies")
	for node in main.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if (node is Control or node is CanvasLayer) and node != vitals and node != reticle and not reticle.is_ancestor_of(node) and node != recovery_ui and not recovery_ui.is_ancestor_of(node):
			unexpected.append(node.name)
		if node is Timer or (node is CollisionObject3D and node not in bodies):
			unexpected.append(node.name)
		if script != null and "visual_tests" in script.resource_path:
			unexpected.append(script.resource_path)
	check(unexpected.is_empty(), "07 only formal bodies, reticle, live vitals and recovery interface, no viewer")
	check(events.size() == 2 and matches_event(0, &"room_ready", 1, 1, 0)
			and matches_event(1, &"session_ready", 1, 2, 0), "09 first generation event order")

	var spec := RoomSpec.new()
	spec.card = &"B"
	var second := GameSession.new()
	root.add_child(second)
	var bad := RoomSpec.new()
	bad.card = &"invalid"
	check(not second.start(bad, 1) and not second.start(null, 1)
			and not second.active() and second.generation == 0 and second.get_child_count() == 0,
			"08 rejected invalid and absent configuration without partial state")
	# An observer cannot re-enter a transition, even when called synchronously.
	var nested_actions: Array[bool] = []
	var reenter := func(_kind, _id, _gen, _seq, _step, _time):
		nested_actions.append(second.start(spec, 42))
		nested_actions.append(second.reset_for_test())
		second.stop()
	second.lifecycle.connect(reenter)
	check(second.start(spec, -15) and second.active(), "09 observer cannot interrupt startup")
	check(not second.start(spec, 9) and second.initial_seed == -15, "08 reject double start")
	spec.card = &"T1"
	check(second.card == &"B" and second.initial_seed == -15 and session.card == &"R1"
			and session.initial_seed == 31415 and second.room != session.room,
			"08 caller mutation and independent owner do not change either active room")
	second.stop()
	second.stop()
	second.lifecycle.disconnect(reenter)
	check(nested_actions == [false, false, false, false, false, false],
			"09 synchronous observers cannot start, stop or reset during startup or cleanup")
	check(not second.active() and second.card == &"" and second.initial_seed == 0
			and second.get_child_count() == 0 and not second.reset_for_test(),
			"08 stop is idempotent and clears run state")
	second.free()

	var held_room: WeakRef
	var initial_count := session.find_children("*", "", true, false).size()
	var first_frame := Engine.get_process_frames()
	# SceneTree.physics_frame is emitted before nodes simulate the next step.
	while session.physics_step < 12:
		await physics_frame
	display_frames = Engine.get_process_frames() - first_frame
	var duration := 1.0 / Engine.physics_ticks_per_second
	check(session.physics_step == 12 and is_equal_approx(session.logic_seconds, 12 * duration),
			"10 logical seconds accumulate physical deltas at the selected step")
	var earlier := session.last_step_time(duration * 0.20)
	var later := session.last_step_time(duration * 0.70)
	check(earlier < later and earlier == session.last_step_time(duration * 0.20)
			and is_equal_approx(later - earlier, duration * 0.50)
			and is_nan(session.last_step_time(2 * duration)) and is_nan(session.last_step_time(-1)),
			"10 one step distinguishes different offsets and exact equal instants")
	check(session.last_step_time(0.0) < earlier and session.last_step_time(duration) == session.logic_seconds,
			"10 both endpoints of a noninitial physics interval remain addressable")
	trace.append({"step": session.physics_step, "elapsed": session.logic_seconds, "earlier": earlier,
			"later": later, "card": session.card, "seed": session.initial_seed})

	var cycle_checks := {"events": true, "nodes": true, "clock": true, "weak_rooms": true,
			"weak_players": true, "fresh_input": true}
	for index in 12:
		var start_index := events.size()
		var previous_step := session.physics_step
		var previous_time := session.logic_seconds
		var previous_generation := session.generation
		held_room = weakref(session.room)
		var held_player: WeakRef = weakref(session.room.get_node("Cleaner"))
		var reset_ok := session.reset_for_test()
		cycle_checks.weak_rooms = cycle_checks.weak_rooms and held_room.get_ref() == null
		cycle_checks.weak_players = cycle_checks.weak_players and held_player.get_ref() == null
		var next_player = session.room.get_node("Cleaner")
		cycle_checks.fresh_input = cycle_checks.fresh_input and next_player.move_direction == Vector3.ZERO \
				and next_player.motion_velocity == Vector3.ZERO and not next_player.primary_held
		cycle_checks.clock = cycle_checks.clock and reset_ok and session.physics_step == 0 \
				and session.logic_seconds == 0 and session.generation == previous_generation + 1 \
				and session.card == &"R1" and session.initial_seed == 31415
		cycle_checks.nodes = cycle_checks.nodes and session.get_child_count() == 1 \
				and session.find_children("*", "", true, false).size() == initial_count
		var closing_sequence := 3 if index == 0 else 4
		cycle_checks.events = cycle_checks.events and events.size() == start_index + 4 \
				and matches_event(start_index, &"cleanup_started", previous_generation, closing_sequence, previous_step) \
				and events[start_index].seconds == previous_time \
				and matches_event(start_index + 1, &"room_ready", previous_generation + 1, 1, 0) \
				and matches_event(start_index + 2, &"session_ready", previous_generation + 1, 2, 0) \
				and matches_event(start_index + 3, &"reset_completed", previous_generation + 1, 3, 0)
	check(cycle_checks.events and session.lifecycle.get_connections().size() == 2
			and session.lifecycle.is_connected(observe)
			and session.lifecycle.is_connected(main._on_session_event)
			and session.combat.resolved.get_connections().size() == 1,
			"09 twelve resets have exactly one observation per event in lifecycle order")
	check(cycle_checks.clock, "11 identical configuration, seed and reset input restart the same clock")
	check(cycle_checks.nodes and cycle_checks.weak_rooms,
			"12 twelve reconstructed rooms keep stable node counts and release every previous room")
	check(cycle_checks.weak_players and cycle_checks.fresh_input,
			"12 every previous player expired, each new player starts without movement or primary intent")
	var own_id := session.get_instance_id()
	var last_room: WeakRef = weakref(session.room)
	var last_player: WeakRef = weakref(session.room.get_node("Cleaner"))
	var last_session: WeakRef = weakref(session)
	var before_free := events.size()
	main.free()
	check(events.size() == before_free + 1 and matches_event(before_free, &"cleanup_started", 13, 4, 0),
			"09 normal tree exit publishes final cleanup once")
	check(sources.all(func(id): return id == own_id), "09 observation identity matches sender throughout")
	check(last_room.get_ref() == null and last_session.get_ref() == null and last_player.get_ref() == null,
			"12 owner, active room and player are destroyed on exit")
	await process_frame
	await process_frame
	counts = {"nodes_before": baseline_nodes, "nodes_after": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			"orphans_before": baseline_orphans, "orphans_after": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			"active_descendants": initial_count, "reset_count": 12, "events": events.size()}
	check(counts.nodes_before == counts.nodes_after and counts.orphans_before == counts.orphans_after,
			"12 node and orphan monitors return to starting baselines")
	trace.append({"events": events})
	print("P3A_SESSION ", JSON.stringify({"checks": checks, "failures": failures, "trace": trace,
			"display_frames": display_frames, "physics_hz": Engine.physics_ticks_per_second, "counts": counts}))
	quit(0 if failures.is_empty() else 1)


func matches_event(index: int, kind: StringName, generation: int, sequence: int, step: int) -> bool:
	if index >= events.size():
		return false
	var event := events[index]
	return event.kind == kind and event.generation == generation and event.sequence == sequence \
			and event.step == step and (step != 0 or event.seconds == 0.0)
