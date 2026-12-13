extends SceneTree

const Practice := preload("res://tools/p5_wave1/practice.gd")
const Music := preload("res://scripts/presentation/campaign_music.gd")
const Sample := preload("res://scenes/visual_tests/p2_f/audio/track.gd")
const AudioDrain := preload("res://tools/p5_wave2/audio_drain.gd")
var _game: Node
var _test_music: AudioStreamPlayer
var _checks: Array[Dictionary] = []
var _positions: Array[float] = []
var _wav_path: String
var _sfx_peak := -200.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var output := OS.get_cmdline_user_args()[0]
	_wav_path = output.path_join("formal-sfx-capture.wav")
	_game = Practice.mount(root, output, "core")
	if _game == null:
		quit(2)
		return
	if OS.get_cmdline_user_args().has("exit"):
		await _test_confirmed_exit()
		return
	var approvals := {
		Music.SCAN: {"builtin":_fixture(Music.SCAN)},
		Music.SECTORS: {"builtin":_fixture(Music.CORE), "external":_fixture(Music.SECTORS)},
		Music.CORE: {"builtin":_fixture(Music.CORE).merged({"repository":false}, true),
			"external":_fixture(Music.CORE)},
	}
	_test_music = Music.new()
	_game.add_child(_test_music)
	_test_music.setup(_game.flow, null, approvals, _game.ui)
	_assert("生产音乐只配置正式许可清单，三轨试音与之隔离", _game.music.starts == 0
		and not _game.music.playing and _game.music.source == "silent" and Music.APPROVED.is_empty())
	_assert("软件 MUSIC-01，获准内置优先且只有一个播放器实例", _test_music.track == Music.SCAN
		and _test_music.source == "builtin" and _test_music.playing and _test_music.max_polyphony == 1)
	var previous := 0.0
	var wraps := 0
	for i in 49:
		await create_timer(0.057).timeout
		var cursor := _test_music.get_playback_position()
		if previous - cursor > 0.5:
			wraps += 1
		_positions.append(cursor)
		previous = cursor
	_assert("原生音频位置实际回绕至少两次，保持同一播放实例", wraps >= 2 and _test_music.starts == 1, wraps)
	_game.desktop.entries["继续游戏"].pressed.emit()
	await _seconds(0.14)
	# process_frame precedes the player's _process. Cold room loading can
	# consume the whole wait before the first update of the new scene.
	var at_timer := [_test_music.track, _test_music.starts, _test_music.source]
	await RenderingServer.frame_post_draw
	_assert("实际继续 CP-BOSS，MUSIC-02 仅从匹配的外部来源起播",
		_game.session.card == &"ACCESS" and _test_music.track == Music.SECTORS
		and _test_music.source == "external" and _test_music.decisions[0].result == "identity"
		and _test_music.starts == 2 and _test_music.playing,
		{"timer":at_timer, "drawn":[_test_music.track, _test_music.starts, _test_music.source]})
	var before := _test_music.get_playback_position()
	var start_us := Time.get_ticks_usec()
	_key(KEY_ESCAPE)
	await _seconds(0.21)
	var paused := _test_music.get_playback_position()
	var pause_us := Time.get_ticks_usec()
	var continued: bool = _game.session.suspended and _test_music.playing and not _test_music.stream_paused
	var paused_bed: bool = _game.audio._ambience.stream_paused
	var quiet_world: bool = not _game.audio._voices.any(func(row): return row.scope == "world" and row.player.playing)
	_key(KEY_ESCAPE)
	await _seconds(0.15)
	var resumed := _test_music.get_playback_position()
	var end_us := Time.get_ticks_usec()
	_assert("真正 Esc 暂停与恢复连续播放，暂停世界声清理且环境音续播",
		continued and not _game.session.suspended and _test_music.playing and paused_bed and quiet_world
		and _advanced(before, paused, pause_us - start_us) and _advanced(paused, resumed, end_us - pause_us)
		and not _game.audio._ambience.stream_paused and _test_music.starts == 2,
		{"positions":[before, paused, resumed], "elapsed_us":[pause_us - start_us, end_us - pause_us]})

	# Capture the formal SFX bus only. The separate music fixture has no route into this recording.
	var bus := AudioServer.get_bus_index(&"SFX")
	var record := AudioEffectRecord.new()
	record.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus, record)
	record.set_recording_active(true)
	var player: Node = _game.session.room.get_node("Cleaner")
	player.set_replay_enabled(true)
	await _input(Vector2.ZERO, false, false, true)
	await _input()
	await _input(Vector2.ZERO, false, false, true)
	await _seconds(0.22)
	_assert("净化的真实付费执行和冷却拒绝分别发声",
		_game.audio.played.get("pulse", 0) == 1 and _game.audio.played.get("cooldown", 0) == 1
		and _game.audio.families.get("SA-08", 0) == 1)
	await _input(Vector2.UP, true, true)
	var at_entry := []
	for i in 300:
		if _game.session.card == &"B" and at_entry.is_empty():
			at_entry = [_game.flow.phase, _game.session.boss == null, _game.music.track,
				_test_music.track, _test_music.starts]
		if _game.flow.phase == "battle":
			break
		await _input(Vector2.UP, true)
	_assert("跨入 Boss 房即切第三轨，早于激活、演出和开战",
		at_entry == ["prepare", true, Music.CORE, Music.CORE, 3], at_entry)
	await _seconds(0.23)
	_assert("Boss 开战不重启第三轨，构建或仓库许可缺项的内置音源被拒",
		_game.session.card == &"B" and _game.flow.phase == "battle" and _test_music.track == Music.CORE
		and _test_music.source == "external" and _test_music.decisions[0].result == "permission"
		and _test_music.starts == 3 and not _game.music.playing)
	await _input(Vector2.ZERO, true)
	await _seconds(1.55)
	_key(KEY_ESCAPE)
	await _seconds(0.2)
	var battle_position := _test_music.get_playback_position()
	_assert("Boss 暂停保留 BGM 单实例，世界声不持续", _test_music.playing and _test_music.starts == 3
		and battle_position > 0.0 and _game.session.suspended
		and not _game.audio._voices.any(func(row): return row.scope == "world" and row.player.playing))
	record.set_recording_active(false)
	var captured := record.get_recording()
	var wrote := captured != null and captured.get_length() > 2.0 and captured.save_to_wav(_wav_path) == OK
	AudioServer.remove_bus_effect(bus, 0)
	_assert("WASAPI 正式音效总线有输出，采样未触及满幅", wrote and _sfx_peak > -36.0 and _sfx_peak < -1.0,
		{"seconds":captured.get_length() if captured else 0.0, "peak_sampled_db":_sfx_peak})
	_key(KEY_ESCAPE)
	for i in 1080:
		if not _game.flow.failure_reason().is_empty():
			break
		var point: Vector3 = player.position
		await _input(Vector2(-6 - point.x, 3 - point.z).limit_length())
	var generation: int = _game.session.generation
	_assert("真实 Boss 战败时停止环境与战斗音，音乐保持当前 Boss 区段",
		_game.flow.failure_reason() == "player_dead" and _test_music.track == Music.CORE and _test_music.starts == 3
		and _game.audio.ambience_id.is_empty() and _game.audio.played.get("failure", 0) == 1)
	for button: Button in _game.ui._buttons.get_children():
		if button.text == "重新执行":
			button.pressed.emit()
			break
	await _seconds(0.15)
	_assert("真实重试重绑战前区段 MUSIC-02，保持单实例和合法存档",
		_game.session.generation > generation and _game.session.card == &"ACCESS"
		and _game.flow.failure_reason().is_empty() and _test_music.track == Music.SECTORS and _test_music.starts == 4)
	_game._open_software()
	await _seconds(0.12)
	_assert("真实返回软件释放战场、环境和战斗声音，并切回 MUSIC-01", not _game.session.active()
		and _game.audio.ambience_id.is_empty() and _game.audio.voice_count() == 0
		and _test_music.track == Music.SCAN and _test_music.starts == 5)
	var invalid: Dictionary = _test_music._verify(Music.SCAN, "external", _fixture(Music.SCAN).merged({"sha256":"other"},true))
	var original: Dictionary = _test_music._verify(Music.SCAN, "external", _fixture(Music.SCAN).merged({"arrangement":"original"},true))
	_assert("散列不一致和原声条目分别拒绝", invalid.result == "digest" and original.result == "identity"
		and invalid.stream == null and original.stream == null)
	await _test_takeover()
	var starts: int = _test_music.starts
	_test_music._prepare({})
	_test_music._select(Music.SECTORS)
	_assert("两级缺失保持静默，不继续播放上一首且无回退至原声", _test_music.track == Music.SECTORS
		and _test_music.starts == starts and _test_music.source == "silent" and _test_music.stream == null and not _test_music.playing)
	_test_music.halt()
	_assert("停止后解除房间监听，播放器与缓存释放", not _test_music.is_processing()
		and not _game.flow.resolved.is_connected(_test_music._on_room_change)
		and _test_music.stream == null and _test_music._choices.is_empty())
	var report := FileAccess.open(output.path_join("audio.json"), FileAccess.WRITE)
	report.store_line(JSON.stringify({"driver":AudioServer.get_driver_name(), "mix_hz":AudioServer.get_mix_rate(),
		"checks":_checks, "loop_positions":_positions, "sfx_families":_game.audio.families,
		"runtime_peak_voices":_game.audio.peak_voices}, "  ", true, true))
	report.close()
	await AudioDrain.run(self, _game)
	_game.free()
	var failures := _checks.filter(func(row): return not row.passed).size()
	print("P5 NATIVE AUDIO ", _checks.size(), " checks, ", failures, " failures. ", AudioServer.get_driver_name())
	quit(int(failures > 0))


func _test_takeover() -> void:
	# Only this probe's private practice profile is used. The skip route sets
	# flow.phase to story while initialization still covers the takeover UI.
	var starts: int = _test_music.starts
	var marked: bool = _game.flow._write_marker("tutorial.flag", _game.flow.MARKER)
	_game._begin_scan(true, true)
	var early := false
	var timeout := Time.get_ticks_msec() + 8000
	while _game.ui.page != "story" and Time.get_ticks_msec() < timeout:
		if _test_music.starts != starts or _test_music.track != Music.SCAN or _game.music.track != Music.SCAN:
			early = true
		await process_frame
	var takeover: bool = marked and not early and _game.ui.page == "story" and _game.session.card == &"STORY" \
		and not _game.session.grid.story_complete() and _game.music.track == Music.SECTORS \
		and not _game.music.playing and _test_music.track == Music.SECTORS and _test_music.starts == starts + 1
	_assert("跳过教学时初始化仍为第一轨，接管提示首帧已选第二轨", takeover,
		[_game.ui.page, _game.music.track, _test_music.track, early])
	if _game.ui.page == "story":
		_key(KEY_E)
		await _seconds(0.1)
		_assert("按 E 接管后第二轨连续播放", _game.session.grid.story_complete()
			and _test_music.track == Music.SECTORS and _test_music.playing and _test_music.starts == starts + 1)
	_game._open_software()
	await _seconds(0.1)


func _test_confirmed_exit() -> void:
	_game.desktop.entries["继续游戏"].pressed.emit()
	await _seconds(0.20)
	var previous: WeakRef = weakref(_game.session.room)
	var account = _game.session.resources
	var started: bool = _game.audio._ambience.playing
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	for button: Button in _game.ui._buttons.get_children():
		if button.text == "确认退出":
			button.pressed.emit()
			var stopped: bool = not _game.session.active() and previous.get_ref() == null and not account.active \
				and _game.audio.voice_count() == 0 and not _game.audio._ambience.playing \
				and _game.music.stream == null and not _game.music.playing
			print("P5 CONFIRMED EXIT focused room, resource account and native audio released: ", started and stopped)
			if not (started and stopped):
				quit(1)
			return
	print("FAIL confirmed exit button missing")
	quit(1)


func _fixture(id: String) -> Dictionary:
	# The existing one-second P2-F signal is used exclusively by this private player.
	return {"path":Sample.SAMPLE, "sha256":Sample.DIGEST, "id":id, "arrangement":"8-bit",
		"game_use":true, "repository":true, "build":true}


func _input(move := Vector2.ZERO, shoot := false, dash := false, pulse := false) -> void:
	var player: Node = _game.session.room.get_node("Cleaner")
	var pointer: Vector2 = _game.session.room.camera.unproject_position(Vector3(0, 0, -4))
	player.set_replay_input(move, pointer, true, shoot, dash, pulse)
	await physics_frame
	_peak()


func _advanced(before: float, after: float, elapsed_us: int) -> bool:
	# Unwrap the one-second fixture against real time, allowing for mixer buffers.
	var period := _test_music.stream.get_length()
	var seconds := elapsed_us / 1000000.0
	var wraps := roundi((seconds - (after - before)) / period)
	var advance := after - before + wraps * period
	return wraps >= 0 and advance > 0 and absf(advance - seconds) < 0.08


func _seconds(seconds: float) -> void:
	var end := Time.get_ticks_msec() + roundi(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
		_peak()


func _peak() -> void:
	var bus := AudioServer.get_bus_index(&"SFX")
	_sfx_peak = maxf(_sfx_peak, maxf(AudioServer.get_bus_peak_volume_left_db(bus, 0),
		AudioServer.get_bus_peak_volume_right_db(bus, 0)))


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _assert(name: String, passed: bool, actual: Variant = null) -> void:
	_checks.append({"name":name, "passed":passed, "actual":actual})
	print("PASS " if passed else "FAIL ", name, "  ", actual if actual != null else "")
