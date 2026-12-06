extends SceneTree

# Two hardware-style key/pointer transitions within one physics interval.
# Window.push_input delivers the genuine GDScript input handlers with
# coordinates already transformed into viewport pixels. This is engine
# input injection, not a claim about an operator or the Windows input queue.
const MAIN := preload("res://main.tscn")
var rows := []


func _initialize() -> void:
	run.call_deferred()


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	root.push_input(e,true)


func pointer(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	root.push_input(e,true)


func run() -> void:
	var game := MAIN.instantiate()
	root.add_child(game)
	var session = game.session
	for mode in 2:
		session.reset_for_test()
		session.set_physics_process(false)
		var player = session.room.get_node("Cleaner")
		player._set_focus(true)
		player._enter_window()
		var left: Vector2 = session.room.camera.unproject_position(player.global_position+Vector3.LEFT*4)
		var journal := []
		session.resources.recorded.connect(func(e):
			if e.kind=="dash":
				journal.append(e.duplicate(true)))
		pointer(left if mode==0 else Vector2(-32,500))
		if mode==0:
			key(KEY_D,true)
		key(KEY_SPACE,true)
		var down_heading: Vector3 = player.dash_heading()
		key(KEY_SPACE,false)
		if mode==0:
			key(KEY_D,false)
		else:
			pointer(left)
		var end_heading: Vector3 = player.dash_heading()
		session._physics_process(1.0/60)
		var passed: bool = journal.size()==1 and end_heading.dot(Vector3.LEFT)>.999 and (
				(down_heading.dot(Vector3.RIGHT)>.999 and journal[0].actual==-20 and player.dash_direction.dot(Vector3.RIGHT)>.999)
				if mode==0 else (down_heading.is_zero_approx() and journal[0].reason=="direction" and player.dash_until<0))
		rows.append({"case":"right_pressed_then_released" if mode==0 else "invalid_then_valid_pointer",
			"on_press":down_heading, "at_tick":end_heading, "dash_direction":player.dash_direction,
			"ledger":journal,"passed":passed})
	var file := FileAccess.open(OS.get_cmdline_user_args()[0]+"/results.json",FileAccess.WRITE)
	file.store_line(JSON.stringify(rows,"  ",true,true))
	file.close()
	game.free()
	var failures := rows.filter(func(r):return not r.passed).size()
	print("P3-D within-tick dash input: ",rows.size()," scenarios, failures=",failures)
	quit(int(failures>0))
