extends SceneTree

const REVIEW := preload("res://tools/p3_b/room_review.tscn")
const MAIN := preload("res://main.tscn")

var checks: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


func check(label: String, ok: bool) -> void:
	checks.append({"assertion": label, "passed": ok})


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release, true)


func physical_key(key: Key, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	event.echo = echo
	root.push_input(event, true)


func run() -> void:
	var main := MAIN.instantiate()
	root.add_child(main)
	press(KEY_4)
	check("formal R1 ignores review room selection", main.session.card == &"R1" and main.session.generation == 1)
	# Deliberately exercise Godot's global action state apart from native key events.
	var player = main.session.room.get_node("Cleaner")
	var start: Vector3 = player.global_position
	Input.action_press("ui_right")
	var action := InputEventAction.new()
	action.action = &"ui_accept"
	action.pressed = true
	Input.parse_input_event(action)
	Input.flush_buffered_events()
	for step in 5:
		await physics_frame
	check("Godot action injection alone has no player movement or primary intent",
			Input.is_action_pressed("ui_right") and player.global_position == start
			and player.move_direction == Vector3.ZERO and not player.primary_held)
	Input.action_release("ui_right")
	var release_action := action.duplicate() as InputEventAction
	release_action.pressed = false
	Input.parse_input_event(release_action)
	Input.flush_buffered_events()
	physical_key(KEY_W, true)
	physical_key(KEY_D, true)
	await physics_frame
	await physics_frame
	check("Godot physical-key events W+D reach normalized diagonal",
			player.move_direction.is_equal_approx(Vector3(1, 0, -1).normalized()))
	physical_key(KEY_A, true)
	await physics_frame
	check("opposing A+D cancel while W remains held", player.move_direction == Vector3.FORWARD)
	physical_key(KEY_A, false)
	physical_key(KEY_D, false)
	physical_key(KEY_W, false)
	physical_key(KEY_D, true, true)
	for step in 8:
		await physics_frame
	check("released directions stay clear across an echo", player.move_direction == Vector3.ZERO
			and player.motion_velocity.is_zero_approx())
	root.mouse_entered.emit()
	var click := InputEventMouseButton.new()
	click.position = Vector2(1300, 450)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	check("content press gains primary eligibility", player.pointer_valid and player.primary_held)
	var previous_aim: Vector3 = player.aim_direction
	root.mouse_exited.emit()
	var outside_press := click.duplicate() as InputEventMouseButton
	outside_press.position = Vector2(200, 300)
	root.push_input(outside_press, true)
	check("synthetic in-content coordinates after window exit cannot restore aim or eligibility",
			not player.pointer_valid and not player.primary_held and player.aim_direction == previous_aim)
	root.mouse_entered.emit()
	check("reentering a window does not reinstate a held click", not player.primary_held)
	var release_click := outside_press.duplicate() as InputEventMouseButton
	release_click.pressed = false
	root.push_input(release_click, true)
	main.free()
	check("player exit restores native pointer", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	var review := REVIEW.instantiate()
	root.add_child(review)
	check("review starts in M", review.session.card == &"R1")
	var cards := [ &"T1", &"R1", &"R3", &"B" ]
	for i in cards.size():
		var previous: WeakRef = weakref(review.session.room.get_node("Cleaner"))
		press((KEY_1 + i) as Key)
		check("key %d starts %s and releases previous player" % [i + 1, cards[i]],
				review.session.card == cards[i] and previous.get_ref() == null)
	review.free()
	var failures := checks.filter(func(item: Dictionary) -> bool: return not item.passed)
	print("P3B_REVIEW ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
