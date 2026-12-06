extends SceneTree

const D := "res://scenes/visual_tests/p2_d/inspection.tscn"
const F := "res://scenes/visual_tests/p2_f/concurrency.tscn"
var observations: Array = []
var assertions := {}
var out := ""
var started := 0
var stamps := PackedInt64Array()

func observe(label: String, cycle: int = 0) -> Dictionary:
	var entry := {"event":label,"cycle":cycle,"wall_s":(Time.get_ticks_usec()-started)/1e6,
		"nodes":get_node_count(),"orphans":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"engine_static_bytes":OS.get_static_memory_usage(),"engine_peak_bytes":OS.get_static_memory_peak_usage(),
		"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}
	observations.append(entry)
	return entry

func settle(frames: int = 8) -> void:
	for i in frames:
		await process_frame

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var requested := float(args[1])
	Engine.max_fps = 60
	root.unfocusable = true
	started = Time.get_ticks_usec()
	await settle(60)
	var base := observe("empty tree")
	var single = load(D).instantiate()
	root.add_child(single)
	single.set_process_input(false)
	single.select_demo(4,0)
	while single.playing:
		await process_frame
	observe("natural single completion")
	assertions["single reached end"] = is_equal_approx(single.elapsed,single.end_time()) and single.cleaner.active_effects()==0 and single.cleaner.streams.is_empty()
	single.free()
	await settle(60)
	observe("released single")
	var view = load(F).instantiate()
	root.add_child(view)
	view.set_process_input(false)
	assertions["D02 rendering"] = RenderingServer.get_current_rendering_method()=="forward_plus" and "5060" in RenderingServer.get_video_adapter_name() and view.stage.msaa_3d == Viewport.MSAA_4X and view.stage.size == Vector2i(1920,1080)
	view.select_room("R6")
	view.playing = true
	while view.clip_time < 0.8:
		await process_frame
	observe("concurrent effects active")
	view.playing = false
	var held: float = view.clip_time
	await settle(20)
	assertions["pause holds clock"] = is_equal_approx(held,view.clip_time)
	view.playing = true
	await settle(10)
	assertions["resume advances clock"] = view.clip_time > held
	var retired = weakref(view.room)
	view.select_room("R5")
	assertions["mid-event switch releases old room"] = retired.get_ref() == null and view.key=="R5" and view.clip_time==0
	view.playing = true
	await settle(30)
	view.select_room("R5")
	assertions["reset starts idle at zero"] = not view.playing and view.clip_time==0
	view.select_room("R6")
	var begin := Time.get_ticks_usec()
	stamps.append(begin)
	var cycle := 0
	var next := begin
	var completed := true
	var first_rest: Dictionary = {}
	var last_rest: Dictionary = {}
	while (Time.get_ticks_usec()-begin)/1e6 < requested or cycle < (100 if requested >= 600 else 1):
		cycle += 1
		view.sample_at(0)
		view.playing = true
		while view.playing:
			await process_frame
			stamps.append(Time.get_ticks_usec())
			if Time.get_ticks_usec() >= next:
				observe("sustained active",cycle)
				next = Time.get_ticks_usec()+5000000
		completed = completed and is_equal_approx(view.clip_time,view.duration)
		await process_frame
		stamps.append(Time.get_ticks_usec())
		await process_frame
		stamps.append(Time.get_ticks_usec())
		last_rest = observe("natural concurrent completion",cycle)
		if cycle==1:
			first_rest = last_rest
	var seconds := (Time.get_ticks_usec()-begin)/1e6
	assertions["every replay naturally completed"] = completed
	assertions["end-of-cycle nodes and orphans stable"] = first_rest.nodes==last_rest.nodes and first_rest.orphans==last_rest.orphans
	var released = weakref(view)
	view.free()
	await settle(120)
	var final := observe("final release")
	assertions["released viewer and nodes returned to baseline"] = released.get_ref()==null and final.nodes==base.nodes and final.orphans==base.orphans
	var released_counts: Array = []
	for i in 3:
		var remount = load(F).instantiate()
		root.add_child(remount)
		remount.set_process_input(false)
		remount.sample_at(0.8)
		await settle(8)
		remount.free()
		await settle(60)
		var rest := observe("reload then release", i + 1)
		released_counts.append([rest.nodes,rest.orphans,rest.resources,rest.objects])
	assertions["three warm releases stable"] = released_counts[0] == released_counts[1] and released_counts[1] == released_counts[2]
	var raw := FileAccess.open(out.path_join("concurrent-intervals.csv"),FileAccess.WRITE)
	raw.store_line("frame,timestamp_us,interval_us")
	for i in range(1,stamps.size()):
		raw.store_line("%d,%d,%d" % [i,stamps[i],stamps[i]-stamps[i-1]])
	raw.close()
	var file := FileAccess.open(out.path_join("recovery.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"cycles":cycle,"sustained_wall_seconds":seconds,"checks":assertions,"observations":observations},"\t") + "\n")
	file.close()
	print("cycles=",cycle," seconds=",seconds," checks=",assertions)
	quit(int(false in assertions.values()))

