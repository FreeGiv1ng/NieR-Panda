extends "res://tools/p5_wave1/route.gd"

const AudioDrain := preload("res://tools/p5_wave2/audio_drain.gd")
var saw_network := 0
var _result_before_report := {}
var _scan_sounds := []
var _last_scan_time := -INF
var _scan_draw_us := PackedInt64Array()
var _scan_shots_peak := 0
var _previous_draw := 0

func connect_main() -> void:
	super.connect_main()
	campaign.finale.network_started.connect(_on_network)
	flow.resolved.connect(_capture_recovery)
	campaign.audio.cue_played.connect(func(cue: String, _family: String, _generation: int) -> void:
		if cue in ["charge", "lock", "b05"]:
			_scan_sounds.append([cue, s.logic_seconds, s.boss._cycle]))


func wait_for_report() -> void:
	var skip := OS.get_cmdline_user_args().has("skip-finale")
	scenario = "P5-D 真实终局"
	_result_before_report = s.grid.snapshot()
	var sequence: int = campaign.finale.starts
	check("真胜利先锁定、真实根净化、再显示报告", flow.victory_locked and s.suspended
		and not s.grid.infected("B.ROOT") and terminal_events.get("final_root_released", 0) == 1
		and campaign.finale.active and sequence == 1 and not campaign.desktop.visible,
		{"zones":campaign.finale.changed, "events":terminal_events.duplicate()})
	if DisplayServer.get_name() != "headless" and not skip:
		await create_timer(1.28).timeout
		await _capture("12-core-breakdown")
	if skip:
		key(KEY_ESCAPE)
		key(KEY_ESCAPE)
	await super.wait_for_report()
	check("自然／重复跳过都只开一次报告且世界结果相同", campaign.finale.starts == sequence
		and campaign.finale.completions == 1 and not campaign.finale.active and campaign.desktop.screen == "report"
		and saw_network == (0 if skip else 1) and _result_before_report == s.grid.snapshot(),
		{"network":saw_network, "starts":campaign.finale.starts, "finishes":campaign.finale.completions,
			"skipped":skip, "elapsed":campaign.finale.elapsed})


func _on_network() -> void:
	saw_network += 1
	if DisplayServer.get_name() != "headless":
		await create_timer(2.55).timeout
		if campaign.finale.active:
			_capture("13-infection-network")


func _capture_recovery(kind: StringName, _generation: int, _at: float, detail: Dictionary) -> void:
	if kind == &"transfer_departure" and detail.portal == "P-02":
		await physics_frame
		var generation: int = s.generation
		key(KEY_E)
		key(KEY_ESCAPE)
		check("P-02 抽离期间重复 E 与 Esc 不重复出发或暂停", flow.phase == "extract" and s.suspended
			and s.generation == generation and ui.page.is_empty(), where())
	if DisplayServer.get_name() == "headless":
		return
	if kind in [&"transfer_departure", &"transfer_arrival"] and detail.portal == "P-02":
		await create_timer(0.23).timeout
		_capture("11-" + str(kind))


func combat_event(event: Dictionary) -> void:
	super.combat_event(event)
	if DisplayServer.get_name() == "headless":
		return
	var label := ""
	if event.type == "boss_phase":
		label = "14-core-phase-" + str(event.phase)
	elif event.type == "boss_action" and event.module in ["lock", "B05"]:
		label = "15-B05-" + event.module
		if event.module == "B05":
			_last_scan_time = event.time
	elif s.card == &"R3" and event.type in ["infection_pulse", "reinfection"] and not event.change.changed.is_empty():
		label = "16-" + event.type
	if not label.is_empty() and not _captures.has(label):
		_captures[label] = true
		if label == "15-B05-B05":
			await create_timer(0.11).timeout
		_capture(label)


func tick(move := Vector2.ZERO, aim := Vector3.ZERO, fire := false, dash := false, pulse := false) -> void:
	await super.tick(move, aim, fire, dash, pulse)
	if DisplayServer.get_name() != "headless" and ui.page == "failure" and not _captures.has("17-cleaner-breakdown"):
		await create_timer(0.34).timeout
		await _capture("17-cleaner-breakdown")


func _record_draw() -> void:
	super._record_draw()
	var now := Time.get_ticks_usec()
	if _previous_draw > 0 and is_instance_valid(s) and s.active() and s.card == &"B" \
			and s.boss != null and flow.phase == "battle":
		if s.boss.scan_charging or not s.boss.scan_origins.is_empty() or s.logic_seconds - _last_scan_time < 0.55:
			_scan_draw_us.append(now - _previous_draw)
			_scan_shots_peak = maxi(_scan_shots_peak, s.combat.shots.size())
	_previous_draw = now


func play() -> bool:
	if journal and not OS.get_cmdline_user_args().has("trace"):
		journal.close()
		journal = null
	if OS.get_cmdline_user_args().has("reinfection"):
		var reinfection := await _test_reinfection()
		await AudioDrain.run(self, campaign)
		return reinfection
	var passed := await super.play()
	if not passed:
		await AudioDrain.run(self, campaign)
		return false
	scenario = "P5-D 真实事件呈现覆盖"
	var counts: Dictionary = campaign.effects.played
	var required := ["movement", "shot", "hit", "block", "cancel", "damage", "spawn", "unshield",
		"clean", "checkpoint", "core", "incense_y", "incense_n"]
	if s.active():
		return false
	if OS.get_cmdline_user_args().has("all-retry"):
		required.append("cleaner_death")
	var vision := check("整线真实事件驱动且表现池释放", counts.has_all(required) and campaign.effects.peak <= 24
		and campaign.effects._root == null and campaign.effects._clouds.is_empty(),
		{"cues":counts, "peak":campaign.effects.peak, "objects_after_release":campaign.effects._clouds.size()})
	var mixer = campaign.audio
	var expected_families := ["SA-01","SA-02","SA-03","SA-04","SA-05","SA-06","SA-07","SA-09","SA-10","SA-11","SA-12"]
	var audio := check("真实整线音效、四区环境音、正式音乐缺轨与范围清理",
		mixer.families.has_all(expected_families) and mixer.ambience_starts.has_all(["AMB-01","AMB-02","AMB-03","AMB-04"])
		and mixer.peak_voices <= mixer.VOICE_LIMIT and mixer.ambience_id.is_empty() and not mixer._ambience.playing
		and campaign.music.selections.has_all(["MUSIC-01","MUSIC-02","MUSIC-03"])
		and campaign.music.starts == 0 and not campaign.music.playing and mixer.played.get("report", 0) == 1,
		{"driver":AudioServer.get_driver_name(), "mix_hz":AudioServer.get_mix_rate(), "families":mixer.families,
			"played":mixer.played, "ambience":mixer.ambience_starts, "music":campaign.music.selections,
			"peak":mixer.peak_voices, "limited":mixer.limited, "steals":mixer.voice_steals})
	var scan := _check_scan_audio()
	if DisplayServer.get_name() != "headless":
		var frames := FileAccess.open(folder.path_join("b05-frames.json"), FileAccess.WRITE)
		frames.store_line(JSON.stringify({"draw_intervals_us":Array(_scan_draw_us), "shot_peak":_scan_shots_peak}))
		frames.close()
	await AudioDrain.run(self, campaign)
	return vision and audio and scan


func _check_scan_audio() -> bool:
	var groups := {}
	for sample in _scan_sounds:
		var cycle: float = sample[2]
		if not groups.has(cycle):
			groups[cycle] = []
		groups[cycle].append(sample)
	var ordered := 0
	for group in groups.values():
		var cues: Array = group.map(func(sample): return sample[0])
		if "b05" in cues and cues == ["charge","lock","b05"] and group[0][1] < group[1][1] and group[1][1] < group[2][1]:
			ordered += 1
	return check("B05 蓄力、锁线、实发各一次，11 轮合用持续发射声", ordered > 0
		and groups.values().all(func(group): return group.filter(func(sample): return sample[0] == "b05").size() <= 1),
		{"ordered_cycles":ordered, "cues":_scan_sounds})


func _test_reinfection() -> bool:
	route_name = "load"
	connect_main()
	if not await campaign_entry() or not await transfer() or not await r1(false) or not await r2("zero") \
			or not await prepare_r3() or not await load_and_retry():
		return false
	var result := check("真实回染发生且效果在失败恢复后释放", campaign.effects.played.get("reinfect", 0) > 0
		and campaign.effects._clouds.is_empty() and s.card == &"STORY" and flow.failure_reason().is_empty(),
		{"visible_cues":campaign.effects.played, "saw_warning":saw_warning, "saw_reinfection":saw_reinfection})
	var audible := check("真实再感染同时播放效果音，R3 战败后停止战斗声",
		campaign.audio.played.get("reinfect", 0) == 1 and campaign.audio.played.get("failure", 0) == 1,
		campaign.audio.played.duplicate())
	campaign._open_software()
	return result and audible
