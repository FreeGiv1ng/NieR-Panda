extends Node

# Native route observer. The screenshot run is separate so GPU readbacks and PNG
# encoding cannot delay any measured frame. Write the journals after the last step.
const WARMUP := 120
var _game: Node
var _folder: String
var _screens := false
var _tick := 0
var _previous_draw := 0
var _frame_rows := []
var _tick_rows := []
var _releases := []
var _pending := []
var _images := {}
var _last_card := ""
var _card_steps := 0
var _last_state := ""
var _live_peak := 0
var _shot_peak := 0


func start(campaign: Node, folder: String, screenshots: bool) -> void:
	_game = campaign
	_folder = folder
	_screens = screenshots
	process_physics_priority = 20
	Engine.max_fps = 60
	_game.session.lifecycle.connect(_lifecycle)
	RenderingServer.frame_post_draw.connect(_drawn)


func _lifecycle(kind: StringName, _owner: int, generation: int, _sequence: int,
		_step: int, _seconds: float) -> void:
	if kind == &"cleanup_started":
		var session = _game.session
		_pending.append({"generation": generation, "card": str(session.card),
			"room": weakref(session.room), "combat": weakref(session.combat),
			"deployment": weakref(session.deployment) if session.deployment != null else null,
			"account": session.resources})


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_game) or not _game.session.active():
		return
	var session = _game.session
	_tick += 1
	var card := str(session.card)
	_card_steps = _card_steps + 1 if card == _last_card else 1
	_last_card = card
	_last_state = str(_game.flow.phase)
	for item in _pending:
		_releases.append({"generation": item.generation, "card": item.card,
			"room_released": item.room.get_ref() == null, "combat_released": item.combat.get_ref() == null,
			"deployment_released": item.deployment == null or item.deployment.get_ref() == null,
			"account_closed": not item.account.active,
			"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))})
	_pending.clear()
	if _screens:
		return
	var live := 0
	for target in session.combat.targets.values():
		if target.hp > 0:
			live += 1
	var shots: int = session.combat.shots.size()
	_live_peak = maxi(_live_peak, live)
	_shot_peak = maxi(_shot_peak, shots)
	_tick_rows.append([_tick, card, _last_state, session.physics_step, live, shots, session.combat.hp,
		session.resources.energy, str(session.mission.status), session.room.camera.global_position.z])


func _drawn() -> void:
	if not is_instance_valid(_game) or not _game.session.active():
		return
	if _screens:
		var key := ""
		var session = _game.session
		var cleaner: Node3D = session.room.get_node("Cleaner")
		if not _game.ui.page.is_empty():
			key = _game.ui.page
		elif _last_state in ["extract", "reconstruct"]:
			if _game.flow.transfer_progress() > 0.45:
				key = _last_state
		elif _last_card == "T2" and _last_state == "battle" and session.combat.shots.size() >= 12:
			for shot in session.combat.shots.values():
				if str(shot.kind) in ["y", "n"]:
					var volley := "T2-ring-" + str(shot.kind)
					if not _images.has(volley):
						key = volley
						break
		elif _last_card == "R1" and _last_state == "battle" and session.combat.shots.size() >= 5:
			key = "R1-fire"
		elif _last_card in ["LINK-02", "LINK-03"] and cleaner.position.distance_to(Vector3(-3,0,0)) <= 1.1:
			key = _last_card + "-bay"
		elif _card_steps >= 3:
			key = _last_card + "-" + _last_state
		if not key.is_empty() and not _images.has(key):
			var viewport := get_viewport()
			_images[key] = viewport.get_texture().get_image().save_png(_folder.path_join(key + ".png"))
		return
	var now := Time.get_ticks_usec()
	if _previous_draw:
		_frame_rows.append([_tick, _last_card, _last_state, now - _previous_draw])
	_previous_draw = now


func _csv(filename: String, header: String, rows: Array) -> void:
	var file := FileAccess.open(_folder.path_join(filename), FileAccess.WRITE)
	file.store_line(header)
	for row in rows:
		file.store_csv_line(PackedStringArray(row))


func finish() -> void:
	RenderingServer.frame_post_draw.disconnect(_drawn)
	set_physics_process(false)
	var viewport := get_viewport()
	var report := {"engine": Engine.get_version_info().string, "adapter": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"display": DisplayServer.get_name(), "size": [viewport.size.x,viewport.size.y],
		"texture": [viewport.get_texture().get_width(),viewport.get_texture().get_height()],
		"msaa": viewport.msaa_3d, "physics_hz": Engine.physics_ticks_per_second,
		"cap": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"releases": _releases, "screenshots": _images}
	if not _screens:
		_csv("frames-us.csv", "route_tick,card,phase,interval_us", _frame_rows)
		_csv("ticks.csv", "route_tick,card,phase,session_step,live_actors,live_shots,hp,energy,mission,camera_z", _tick_rows)
		var sorted := PackedInt64Array()
		for row in _frame_rows:
			if int(row[0]) > WARMUP:
				sorted.append(row[3])
		sorted.sort()
		report.warmup_steps = WARMUP
		report.total_intervals = _frame_rows.size()
		report.measured_intervals = sorted.size()
		report.live_actor_peak = _live_peak
		report.live_shot_peak = _shot_peak
		report.physics_steps = _tick_rows.size()
		if not sorted.is_empty():
			for percent in [50,95,99,100]:
				report["p%d_ms" % percent] = sorted[ceili(sorted.size() * percent / 100.0) - 1] * 0.001
	var output := FileAccess.open(_folder.path_join("window.json"), FileAccess.WRITE)
	output.store_line(JSON.stringify(report, "  ", true, true))
