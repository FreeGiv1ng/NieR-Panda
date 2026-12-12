extends AudioStreamPlayer

# These IDs identify the three DEC-130 arrangements. Add an entry only after
# the corresponding use is documented in the resource register.
const SCAN := "MUSIC-01"
const SECTORS := "MUSIC-02"
const CORE := "MUSIC-03"
const APPROVED := {}
const NORMAL_DB := -13.0

var track := ""
var source := "silent"
var decisions: Array[Dictionary] = []
var starts := 0
var selections := {}
var _flow
var _audio
var _ui
var _choices := {}
var _duck_until := 0.0
var _time := 0.0


func setup(controller, effects_audio, approvals: Dictionary = APPROVED, campaign_ui = null) -> void:
	_flow = controller
	_audio = effects_audio
	_ui = campaign_ui
	_prepare(approvals)
	bus = &"Music"
	max_polyphony = 1
	_flow.resolved.connect(_on_room_change)
	if _audio != null:
		_audio.cue_played.connect(_on_cue)
	_select(SCAN)


func _process(delta: float) -> void:
	_time += delta
	_select(desired_track())
	var safety_gap: bool = _flow.session.active() and _flow.session.card in [&"REST", &"ACCESS"]
	var target := NORMAL_DB - (4.0 if safety_gap else 0.0) - (4.0 if _time < _duck_until else 0.0)
	volume_db = move_toward(volume_db, target, delta * 54.0)


func desired_track() -> String:
	var session = _flow.session
	if not session.active() or _flow.victory_locked:
		return SCAN
	if session.card == &"B":
		return CORE
	# Skipping the tutorial prepares STORY behind the initialization screen.
	# Wait for the actual prompt, then keep 02 after acknowledgement and CP-01.
	if session.room.sector == "SCAN" and not session.grid.story_complete():
		var takeover: bool = _ui.page == "story" if _ui != null else _flow.phase == "story"
		return SECTORS if takeover else SCAN
	return SECTORS


func _on_room_change(kind: StringName, generation: int, _at: float, detail: Dictionary) -> void:
	# Select on the committed crossing, before the intro or another physics tick.
	if kind == &"frame_entered" and generation == _flow.session.generation and detail.to in ["B", "ACCESS"]:
		_select(desired_track())


func halt() -> void:
	set_process(false)
	if _flow != null and _flow.resolved.is_connected(_on_room_change):
		_flow.resolved.disconnect(_on_room_change)
	if is_instance_valid(_audio) and _audio.cue_played.is_connected(_on_cue):
		_audio.cue_played.disconnect(_on_cue)
	stop()
	stream = null
	_choices.clear()


func _prepare(approvals: Dictionary) -> void:
	_choices.clear()
	# Read approved sources before opening a playable session. Region changes
	# and combat then select cached streams without parsing files on the game clock.
	for id: String in [SCAN, SECTORS, CORE]:
		var row: Dictionary = approvals.get(id, {})
		var disposition := {"choices":[], "source":"silent", "stream":null}
		for kind in ["builtin", "external"]:
			var accepted := _verify(id, kind, row.get(kind, {}))
			disposition.choices.append({"source":kind, "result":accepted.result})
			if accepted.stream != null:
				disposition.source = kind
				disposition.stream = accepted.stream
				break
		_choices[id] = disposition


func _select(id: String) -> void:
	if id == track:
		return
	stop()
	track = id
	var replacement: Dictionary = _choices[id]
	decisions.assign(replacement.choices)
	source = replacement.source
	stream = replacement.stream
	selections[id] = selections.get(id, 0) + 1
	if stream != null:
		volume_db = NORMAL_DB - 9.0
		play()
		starts += 1


func _verify(id: String, kind: String, entry: Dictionary) -> Dictionary:
	var answer := {"result":"unregistered", "stream":null}
	if entry.is_empty():
		return answer
	if entry.get("id") != id or entry.get("arrangement") != "8-bit":
		answer.result = "identity"
		return answer
	if entry.get("game_use") != true or (kind == "builtin"
			and (entry.get("repository") != true or entry.get("build") != true)):
		answer.result = "permission"
		return answer
	var path: String = entry.get("path", "")
	if not FileAccess.file_exists(path):
		answer.result = "missing"
		return answer
	var bytes := FileAccess.get_file_as_bytes(path)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if bytes.is_empty() or hash.finish().hex_encode() != entry.get("sha256"):
		answer.result = "digest"
		return answer
	var recording: AudioStream
	match path.get_extension().to_lower():
		"wav":
			recording = AudioStreamWAV.load_from_buffer(bytes)
			if recording != null:
				recording.loop_mode = AudioStreamWAV.LOOP_FORWARD
				recording.loop_begin = 0
				recording.loop_end = roundi(recording.get_length() * recording.mix_rate)
		"ogg":
			recording = AudioStreamOggVorbis.load_from_buffer(bytes)
			if recording != null:
				recording.loop = true
		"mp3":
			recording = AudioStreamMP3.load_from_buffer(bytes)
			if recording != null:
				recording.loop = true
	if recording == null or recording.get_length() <= 0.0:
		answer.result = "decode"
		return answer
	answer.result = "accepted"
	answer.stream = recording
	return answer


func _on_cue(cue: String, _family: String, _generation: int) -> void:
	if _audio.CUES[cue][1] == 0:
		_duck_until = maxf(_duck_until, _time + 0.32)
