extends "res://tools/p5_wave1/route.gd"

const Drain := preload("res://tools/p5_wave2/audio_drain.gd")

var interval_rows := []
var music_frames := {}
var preceding := 0
var enabled_music := false
var muted := false
var burst_end := -INF
var peak_mix_db := -200.0
var tips_lit := 0
var tips_dark := 0
var tip_errors := 0
var previous_frame := 0
var missed_draws := []
var window_events := []


# Use only the single production player and its normal verifier. No recording
# or machine-specific manifest belongs in the repository or in the report.
func _local_tracks(path: String) -> bool:
	var manifest := ConfigFile.new()
	if manifest.load(path) != OK:
		return false
	var approvals := {}
	for id: String in ["MUSIC-01", "MUSIC-02", "MUSIC-03"]:
		if manifest.get_value(id, "game_use", false) != true or str(
				manifest.get_value(id, "permission_reference", "")).strip_edges().is_empty():
			return false
		approvals[id] = {"external":{"id":id, "arrangement":"8-bit", "game_use":true,
			"path":manifest.get_value(id, "path", ""),
			"sha256":str(manifest.get_value(id, "sha256", "")).strip_edges().to_lower()}}
	var player = campaign.music
	player._prepare(approvals)
	player.track = ""
	player._select(player.desired_track())
	return player.playing and player._choices.values().all(func(item): return item.source == "external")


func _capture(label: String) -> void:
	# Keep the frame fence. Do not read back the GPU or write media during timing.
	_captures[label] = true
	if label == "01-desktop" and muted:
		campaign.settings.volume(0, 0)
	await RenderingServer.frame_post_draw


func wait_for_report() -> void:
	var deadline := Time.get_ticks_msec() + 20000
	while campaign.desktop.screen != "report" and Time.get_ticks_msec() < deadline:
		await process_frame


func combat_event(event: Dictionary) -> void:
	super.combat_event(event)
	if event.type == "boss_action" and event.module == "B05":
		burst_end = event.time + 0.55


func _inspect_tips(charging: bool) -> void:
	var model = s.room._boss_view.model
	for i in 3:
		var tip: MeshInstance3D = model.find_child("Tip%d" % i, true, false)
		var mat: StandardMaterial3D = tip.get_active_material(0)
		var level := mat.emission_energy_multiplier if mat.emission_enabled else 0.0
		if not is_equal_approx(level, 3.5 if charging else 0.0):
			tip_errors += 1
	if charging:
		tips_lit += 1
	else:
		tips_dark += 1


func _record_draw() -> void:
	var now := Time.get_ticks_usec()
	if campaign.music.playing:
		var key: String = campaign.music.track
		music_frames[key] = music_frames.get(key, 0) + 1
	peak_mix_db = maxf(peak_mix_db, maxf(AudioServer.get_bus_peak_volume_left_db(0, 0),
		AudioServer.get_bus_peak_volume_right_db(0, 0)))
	if preceding and s.active():
		if frames != previous_frame + 1:
			missed_draws.append([interval_rows.size() + 1, frames - previous_frame - 1, now - preceding])
		var boss = s.boss
		if boss != null and flow.phase == "battle" and (boss.scan_charging or tips_dark == 0 or tips_lit > 0):
			_inspect_tips(boss.scan_charging)
		var scan: bool = boss != null and (boss.scan_charging or not boss.scan_origins.is_empty()
			or s.logic_seconds <= burst_end)
		interval_rows.append([now - preceding, s.card, flow.phase, boss.phase if boss != null else 0,
			int(scan), s.combat.shots.size(), s.combat.hp, roundi(s.resources.energy * 100),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), s.combat.last_step_usec,
			int(campaign.music.playing), int(AudioServer.is_bus_mute(0)), int(s.suspended)])
	preceding = now
	previous_frame = frames


func _window_event(label: String) -> void:
	window_events.append([label, frames, interval_rows.size(), root.mode, root.has_focus()])


func play() -> bool:
	_window_event("initial")
	root.focus_entered.connect(_window_event.bind("focus_in"))
	root.focus_exited.connect(_window_event.bind("focus_out"))
	root.visibility_changed.connect(_window_event.bind("visibility"))
	if journal:
		journal.close()
		journal = null
	var args := OS.get_cmdline_user_args()
	muted = args.has("mute")
	enabled_music = args.has("music")
	if enabled_music and not check("三轨限本机校验通过", _local_tracks(args[args.find("music")+1])):
		await Drain.run(self, campaign)
		return false
	var passed := await super.play()
	if RenderingServer.frame_post_draw.is_connected(_record_draw):
		RenderingServer.frame_post_draw.disconnect(_record_draw)
	var audio = campaign.audio
	var player = campaign.music
	var info := {"engine":Engine.get_version_info().string, "cpu":OS.get_processor_name(),
		"ram":OS.get_memory_info().physical, "gpu":RenderingServer.get_video_adapter_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_current_rendering_method(), "client":str(root.size),
		"viewport":str(root.get_texture().get_size()), "msaa":root.msaa_3d,
		"dpi":DisplayServer.screen_get_dpi(), "refresh":DisplayServer.screen_get_refresh_rate(),
		"vsync":DisplayServer.window_get_vsync_mode(), "limit":Engine.max_fps,
		"physics":Engine.physics_ticks_per_second, "audio":AudioServer.get_driver_name(),
		"hz":AudioServer.get_mix_rate(), "ambience":audio.ambience_starts, "sfx":audio.played,
		"voices":audio.peak_voices, "music_starts":player.starts, "music_frames":music_frames,
		"polyphony":player.max_polyphony, "peak_db":peak_mix_db, "muted":muted,
		"released":releases, "effects_peak":campaign.effects.peak, "inputs":abilities,
		"victory_lock_after_return":flow.victory_locked, "slot":flow.slot_info().state,
		"draw_gaps":missed_draws, "window":window_events,
		"tips_lit":tips_lit, "tips_dark":tips_dark, "tip_errors":tip_errors, "frames":interval_rows.size()}
	print("P6 ", info)
	var good := check("正式链路、真实输出、资源释放和完成档", passed and info.slot == "completed"
		and root.size == Vector2i(1920,1080) and root.msaa_3d == Viewport.MSAA_4X
		and info.driver == "vulkan" and info.renderer == "forward_plus" and info.audio != "Dummy"
		and audio.ambience_starts.size() == 4 and not audio._ambience.playing and audio.peak_voices <= 8
		and campaign.effects._clouds.is_empty() and not s.active() and not interval_rows.is_empty()
		and tips_lit > 0 and tips_dark > 0 and tip_errors == 0
		and (music_frames.size() == 3 if enabled_music else player.starts == 0)
		and player.max_polyphony == 1 and muted == AudioServer.is_bus_mute(0))
	# Flush only after the final sample.
	var output := FileAccess.open(folder.path_join("intervals.csv"), FileAccess.WRITE)
	output.store_line("us,card,state,phase,b05,shots,hp,energy_x100,nodes,orphans,combat_us,music,muted,suspended")
	for row: Array in interval_rows:
		output.store_csv_line(PackedStringArray(row))
	output.close()
	FileAccess.open(folder.path_join("device.json"), FileAccess.WRITE).store_line(JSON.stringify(info, "  "))
	await Drain.run(self, campaign)
	return good
