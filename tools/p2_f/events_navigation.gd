extends SceneTree

const HUB := "res://scenes/visual_tests/p2_f/inspection.tscn"
const EVENTS := "res://scenes/visual_tests/p2_f/concurrency.tscn"
var report := {"input":"headless Window.push_input key press and release","checks":{},"uids":{},"frames":{}}
var failed := []

func _initialize() -> void:
	run.call_deferred()

func check(label: String, yes: bool) -> void:
	report.checks[label] = yes
	if not yes:
		failed.append(label)

func hit(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await process_frame

func run() -> void:
	var argv := OS.get_cmdline_user_args()
	if argv.size() != 1:
		quit(2)
		return
	var start := change_scene_to_file(HUB)
	await scene_changed
	check("hub loaded",start == OK and current_scene.scene_file_path==HUB)
	await hit(KEY_F2)
	check("F2 entered concurrency",current_scene.scene_file_path==EVENTS)
	if current_scene.scene_file_path==EVENTS:
		check("R6 default",current_scene.key=="R6")
		await hit(KEY_4)
		check("R5 mapped",current_scene.key=="R5")
		await hit(KEY_Q)
		check("grade Q",current_scene.grade==1)
		await hit(KEY_F9)
	check("F9 returned to hub",current_scene.scene_file_path==HUB)
	if current_scene.scene_file_path==HUB:
		check("empty after return",current_scene.level==0 and current_scene.get_shot_counts()=={"Y":0,"N":0,"W":0})
		await hit(KEY_2)
		await hit(KEY_SPACE)
		var shot = current_scene.flights.tracks[0].actor
		report.frames["single"]={"counts":current_scene.get_shot_counts(),"visible_in_tree":shot.is_visible_in_tree(),"node":str(shot.get_path())}
		check("single projectile present",current_scene.level==1 and shot.is_visible_in_tree() and current_scene.get_shot_counts()=={"Y":0,"N":0,"W":1})
		check("paused after return",not current_scene.playing)
		await hit(KEY_4)
		await hit(KEY_SPACE)
		var live = {"Y":0,"N":0,"W":0}
		for tr in current_scene.flights.tracks:
			if tr.actor.is_visible_in_tree():
				live[tr.kind] += 1
		report.frames["representative"]={"counts":current_scene.get_shot_counts(),"visible_by_type":live,"clock":current_scene.clock}
		check("representative level responds",current_scene.level==3 and live.Y > 0 and live.N > 0 and live.W > 0)
		check("counts match scene instances",current_scene.get_shot_counts()==live)
		var show_help: bool = current_scene.get_node("Help").visible
		await hit(KEY_F1)
		check("help toggles after return",current_scene.get_node("Help").visible!=show_help)
	for file in ["res://scenes/visual_tests/p2_f/concurrency.gd","res://tools/p2_f/events_capture.gd","res://tools/p2_f/events_navigation.gd"]:
		var uid := FileAccess.get_file_as_string(file+".uid").strip_edges()
		report.uids[file]= uid
		check("UID "+file,ResourceUID.get_id_path(ResourceUID.text_to_id(uid))==file and ResourceLoader.get_resource_uid(file)==ResourceUID.text_to_id(uid))
	report["engine"]=Engine.get_version_info().string
	report["failures"]=failed
	var out := FileAccess.open(argv[0],FileAccess.WRITE)
	out.store_line(JSON.stringify(report,"  "))
	out.close()
	print("Navigation checks ",report.checks.size(),"; failures ",failed)
	quit(int(not failed.is_empty()))
