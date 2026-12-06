extends SceneTree

## E.6 — verify the fixed runtime's import graph and the finite mixed fixture.
const MIXED := preload("res://scenes/visual_tests/p2_e/mixed.tscn")
var failures: Array[String] = []
var resources := 0
var edges := 0
var controls := {}

func _initialize() -> void:
	run.call_deferred()

func inspect_resource(path: String) -> void:
	resources += 1
	if not ResourceLoader.exists(path) or ResourceLoader.load(path) == null:
		failures.append("load " + path)
		return
	for record in ResourceLoader.get_dependencies(path):
		edges += 1
		var ref := record.get_slice("::", 0)
		if not ResourceLoader.exists(ref):
			failures.append(path + " -> " + record)

func inspect_dir(path: String) -> void:
	for child in ResourceLoader.list_directory(path):
		var item := path.path_join(child)
		if child.ends_with("/"):
			inspect_dir(item)
		else:
			inspect_resource(item)

func press_space(view: Node) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = true
	view._input(e)

func run() -> void:
	inspect_dir("res://assets")
	inspect_dir("res://scenes")
	inspect_resource("res://main.tscn")
	var baseline := root.get_child_count()
	var view = MIXED.instantiate()
	root.add_child(view)
	await process_frame
	view.set_process(false)
	view._set_focus(true)
	view.sample(0)
	var origin: Vector3 = view.rounds[0].position
	controls["22 shared shots"] = view.rounds.size() == 22
	press_space(view)
	view._process(0.25)
	controls["pause holds world position"] = not view.playing and view.rounds[0].position == origin
	press_space(view)
	view._process(0.25)
	controls["resume advances center at authored velocity"] = view.playing and is_equal_approx(
		view.rounds[0].position.distance_to(origin), view.velocities[0].length() * 0.25)
	view._process(view.PERIOD - 0.25)
	controls["cycle returns to start"] = view.rounds[0].position.is_equal_approx(origin)
	view.queue_free()
	await process_frame
	await process_frame
	controls["scene released"] = root.get_child_count() == baseline
	for label in controls:
		if not controls[label]:
			failures.append(label)
	var report := {"resources_loaded":resources,"dependency_edges":edges,"controls":controls,
		"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
		"device":RenderingServer.get_video_adapter_name(),"failures":failures}
	print("E6_RUNTIME ",JSON.stringify(report))
	quit(int(not failures.is_empty()))
