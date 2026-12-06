extends SceneTree

# Actual renderer wall-frame samples. This script does no trace serialization
# in the measured interval and only drives the regular player's input.
const Lab := preload("res://tools/p4_a/lab.tscn")
const WARMUP := 120
const SAMPLES := 420
var lab: Node
var result := {}
var intervals := PackedInt64Array()
var last_draw := 0
var samples := []
var folder := ""
var measuring := false
var failures := []

func _initialize() -> void:
	run.call_deferred()

func draw() -> void:
	if not measuring: return
	var now := Time.get_ticks_usec()
	if last_draw>0: intervals.append(now-last_draw)
	last_draw = now

func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var ok := root.get_texture().get_image().save_png(folder.path_join(name+".png"))
	if ok != OK: failures.append("screenshot "+name)

func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	lab = Lab.instantiate()
	root.add_child(lab)
	var s = lab.session
	Engine.max_fps = 60
	result = {"adapter":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_current_rendering_method(),"viewport":[root.size.x,root.size.y],
		"texture":[root.get_texture().get_width(),root.get_texture().get_height()],
		"msaa":root.msaa_3d,"physics_hz":Engine.physics_ticks_per_second,"cap":Engine.max_fps,
		"refresh":DisplayServer.screen_get_refresh_rate(),"vsync":DisplayServer.window_get_vsync_mode(),
		"version":Engine.get_version_info().string,"warmup":WARMUP,"sample_ticks":SAMPLES}
	if result.driver!="vulkan" or result.renderer!="forward_plus" or root.msaa_3d!=Viewport.MSAA_4X or result.viewport!=[1920,1080] or result.texture!=result.viewport:
		failures.append("D02 configuration")
	for index in range(1,7):
		if not lab.set_mode(index):
			failures.append("deployment "+str(index))
			break
		var p = s.room.get_node("Cleaner")
		p.set_replay_enabled(true)
		var steps := 140 if index==4 else 95
		for i in steps:
			await physics_frame
			p.set_replay_input(Vector2.ZERO,s.room.camera.unproject_position(Vector3.ZERO),true)
		await capture("mode-%d" % index)
	if lab.set_mode(6):
		var p = s.room.get_node("Cleaner")
		p.set_replay_enabled(true)
		var route := [Vector2(-8,6),Vector2(-8,-6),Vector2(8,-6),Vector2(8,6)]
		var waypoint := 0
		RenderingServer.frame_post_draw.connect(draw)
		for i in WARMUP+SAMPLES:
			await physics_frame
			var delta: Vector2 = route[waypoint]-Vector2(p.position.x,p.position.z)
			if delta.length()<0.35: waypoint = (waypoint+1)%route.size()
			p.set_replay_input(delta.normalized(),s.room.camera.unproject_position(Vector3(0,0,-6)),
				true,i%140<32,i%200==25,i%240==90)
			if i>=WARMUP:
				measuring = true
				var live := 0
				for t in s.combat.targets.values():
					if t.hp>0: live+=1
				samples.append([s.physics_step,s.logic_seconds,live,s.combat.shots.size(),s.combat.hp,s.resources.energy,s.mission.status])
		measuring = false
		RenderingServer.frame_post_draw.disconnect(draw)
		if s.mission.status!="active" or intervals.size()<100: failures.append("live sampling")
		var raw := FileAccess.open(folder.path_join("frames-us.csv"),FileAccess.WRITE)
		raw.store_line("frame,frame_us")
		for i in intervals.size(): raw.store_line("%d,%d" % [i+1,intervals[i]])
		raw.close()
		var ticks := FileAccess.open(folder.path_join("ticks.csv"),FileAccess.WRITE)
		ticks.store_line("step,seconds,live_actors,live_shots,hp,energy,status")
		for sample in samples: ticks.store_csv_line(PackedStringArray(sample))
		ticks.close()
		intervals.sort()
		for percent in [50,95,99,100]:
			if not intervals.is_empty(): result["p%d_ms"%percent] = intervals[ceili(intervals.size()*percent/100.0)-1]*0.001
		result.frames = intervals.size()
		result.actor_peak = samples.map(func(r): return r[2]).max()
		result.shot_peak = samples.map(func(r): return r[3]).max()
	var releases := []
	for i in 12:
		if not lab.set_mode(6):
			failures.append("release deployment")
			break
		await physics_frame
		var old: WeakRef = weakref(s.room)
		var runtime: WeakRef = weakref(s.deployment)
		var world: WeakRef = weakref(s.combat)
		var account = s.resources
		lab.show_selection()
		await process_frame
		await process_frame
		var r := {"cycle":i+1,"room_gone":old.get_ref()==null,"runtime_gone":runtime.get_ref()==null,
			"combat_gone":world.get_ref()==null,"account_closed":not account.active,
			"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"orphans":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)}
		if not r.room_gone or not r.runtime_gone or not r.combat_gone or not r.account_closed or r.orphans:
			failures.append("release "+str(i+1))
		releases.append(r)
	result.releases = releases
	result.failures = failures
	var f := FileAccess.open(folder.path_join("window.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify(result,"  ",true,true))
	f.close()
	lab.free()
	quit(int(not failures.is_empty()))
