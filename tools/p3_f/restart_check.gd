extends SceneTree

const MAIN := preload("res://main.tscn")
const DT := 1.0 / 60.0
var main: Node
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(label: String, passed: bool) -> void:
	if not passed:
		failed += 1
	print(JSON.stringify({"assertion":label,"pass":passed}))


func tick(direction := Vector2.ZERO) -> void:
	var s: Node = main.session
	s.set_physics_process(false)
	await physics_frame
	var player: Node = s.room.get_node("Cleaner")
	player.set_replay_input(direction,Vector2.ZERO,false)
	s._physics_process(DT)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(2)
		return
	var profile := ProjectSettings.globalize_path("user://").replace("\\","/").to_lower()
	var sandbox := str(args[1]).replace("\\","/").to_lower().trim_suffix("/") + "/"
	if not profile.begins_with(sandbox):
		print("isolated APPDATA required")
		quit(2)
		return
	main = MAIN.instantiate()
	root.add_child(main)
	var s: Node = main.session
	var flow: RefCounted = main.recovery
	s.set_physics_process(false)
	match args[0]:
		"uncompleted":
			check("untouched no-slot F5 starts R1",s.card == &"R1" and flow.slot_info().state == "empty")
			check("explicit new starts teaching",flow.new_game(true) and s.card == &"T1")
			s.mission.seal_roster()
			await tick()
			await tick()
			check("advance from completed T1 to unfinished T2",flow.transition("T2") and not flow.tutorial_completed())
		"teach-again":
			check("new process starts at T1 regardless of interrupted T2",s.card == &"T1" and flow.slot_info().state == "empty")
			for room in ["T2","STORY"]:
				s.mission.seal_roster()
				await tick()
				await tick()
				check("legitimate teaching progression " + room,flow.transition(room))
			flow.acknowledge_story()
			var player: Node = s.room.get_node("Cleaner")
			player.set_replay_enabled(true)
			for i in 45:
				await tick(Vector2.UP)
				if flow.can_checkpoint() != "":
					break
			check("write CP01 after necessary story",not flow.preview().is_empty() and flow.confirm())
			check("tutorial independent flag committed",flow.tutorial_completed())
		"continue":
			var ui: Node = main.get_node("RecoveryUI")
			check("startup offers actual slot",ui.page == "startup" and flow.slot_info().state == "checkpoint")
			ui._retry()
			check("new process continues validated checkpoint",s.card == &"STORY" and s.room.get_node("Cleaner").position == Vector3(0,0,1.5) and s.combat.hp == 5 and s.resources.energy == 100)
			check("mandatory gate and teaching marker survive process",s.grid.access_ready("P-01") and flow.tutorial_completed())
		_:
			failed += 1
	main.free()
	print("RESTART ",args[0]," failures=",failed)
	quit(int(failed > 0))
