extends Node

# Observe completed draws. The media pass runs separately from timing.
var _game: Node
var _folder: String
var _screens := false
var _previous := 0
var _physics_tick := 0
var _frames := []
var _images := {}
var _clips := []
var _last_capture := -1
var _first_cycle := {}


func start(campaign: Node, folder: String, screenshots: bool) -> void:
	_game = campaign
	_folder = folder
	_screens = screenshots
	process_physics_priority = 20
	if screenshots:
		DirAccess.make_dir_recursive_absolute(folder.path_join("clip"))
	RenderingServer.frame_post_draw.connect(_drawn)


func _physics_process(_delta: float) -> void:
	_physics_tick += 1


func _drawn() -> void:
	if not is_instance_valid(_game) or not _game.session.active():
		return
	var s = _game.session
	var boss = s.boss
	var phase: int = boss.phase if boss != null else 0
	var now := Time.get_ticks_usec()
	if _screens:
		_media(s,boss,phase)
	elif _previous:
		var hostile := 0
		var white := 0
		for shot: Dictionary in s.combat.shots.values():
			if shot.kind == "player":
				white += 1
			else:
				hostile += 1
		var live := 0
		for t: Dictionary in s.combat.targets.values():
			live += int(t.hp > 0)
		_frames.append([_physics_tick,s.logic_seconds,s.card,_game.flow.phase,phase,
			now-_previous,live,hostile,white,s.deployment.pending.size() if s.deployment else 0,
			s.combat.last_checks,s.combat.last_step_usec,Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),s.combat.hp])
	_previous = now


func _media(s,boss,phase: int) -> void:
	if _last_capture == _physics_tick:
		return
	_last_capture = _physics_tick
	var still := ""
	var clip := ""
	if s.card == &"ACCESS" and _game.ui.page.is_empty():
		still = "access"
	if boss != null and s.mission.status == "active":
		var elapsed: float = s.logic_seconds - boss._cycle
		if phase == 1 and elapsed >= 4.22:
			still = "phase-I-ring"
		if phase == 2:
			if boss.shielded():
				still = "phase-II-shield" if s.combat.targets.has("B.protector") else "phase-II-wait"
			elif elapsed > 1.55:
				still = "phase-II-exposed"
		if phase == 3:
			if elapsed >= 2.5 and elapsed <= 3.7:
				still = "phase-III-spiral"
			elif not boss.scan_origins.is_empty():
				still = "phase-III-locked"
		var limits: Array = [[3.7,6.8],[1.1,3.6],[5.1,8.4]][phase-1]
		if elapsed >= limits[0] and elapsed <= limits[1]:
			if not _first_cycle.has(phase):
				_first_cycle[phase] = boss._cycle
			if _first_cycle[phase] == boss._cycle and _physics_tick % 2 == 0:
				clip = "clip/%d-%06d.jpg" % [phase,_physics_tick]
	if _game.flow.victory_locked:
		still = "final"
	if _images.has(still):
		still = ""
	if still.is_empty() and clip.is_empty():
		return
	var frame := get_viewport().get_texture().get_image()
	if not still.is_empty():
		_images[still] = frame.save_png(_folder.path_join(still+".png"))
	if not clip.is_empty():
		frame.resize(960,540,Image.INTERPOLATE_BILINEAR)
		var err := frame.save_jpg(_folder.path_join(clip),0.93)
		_clips.append([phase,_physics_tick,s.logic_seconds,clip,err])


func finish() -> void:
	RenderingServer.frame_post_draw.disconnect(_drawn)
	var viewport := get_viewport()
	var session = _game.session
	var report := {"engine":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"size":[viewport.size.x,viewport.size.y],"msaa":viewport.msaa_3d,"physics_hz":Engine.physics_ticks_per_second,
		"vsync":DisplayServer.window_get_vsync_mode(),"limit_fps":Engine.max_fps,"images":_images,"clips":_clips,
		"final":{"won":_game.flow.victory_locked,"saved":_game.flow.completion_saved,"shots":session.combat.shots.size(),
		"pending":session.deployment.pending.size() if session.deployment else 0,"account_open":session.resources.active}}
	if not _screens:
		var csv := FileAccess.open(_folder.path_join("frames-us.csv"),FileAccess.WRITE)
		csv.store_line("tick,logic_time,card,state,phase,interval_us,live_targets,enemy_shots,white_shots,pending,checks,combat_us,nodes,orphans,hp")
		for row: Array in _frames:
			csv.store_csv_line(PackedStringArray(row))
	var file := FileAccess.open(_folder.path_join("window.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(report,"  ",true,true))
