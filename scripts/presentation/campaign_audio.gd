extends Node3D

signal cue_played(cue: String, family: String, generation: int)

const DIRECTORY := "res://assets/audio/purge/"
const T := preload("res://scripts/combat/tuning.gd")
const BEDS := {"SCAN":"AMB-01", "DATA":"AMB-02", "PROCESS":"AMB-03", "CORE":"AMB-04"}
const AMBIENCE_VOLUME := -26.0
const VOICE_LIMIT := 8
const CRITICAL := 0

# Family, A0–A3, gain in dB, minimum wall-clock spacing, scope, spatial.
const CUES := {
	"shot":["SA-01",2,-17.0,0.068,"world",false],
	"enemy":["SA-02",2,-17.0,0.12,"world",true],
	"hit":["SA-03",2,-3.0,0.06,"world",true],
	"block":["SA-03",2,-11.0,0.09,"world",true],
	"wall":["SA-03",3,-6.0,0.09,"world",true],
	"cancel":["SA-04",2,-12.0,0.075,"world",true],
	"fragment":["SA-04",2,-2.0,0.10,"world",true],
	"dash":["SA-05",1,-9.0,0.10,"world",false],
	"pulse":["SA-06",1,-10.0,0.16,"world",false],
	"clean":["SA-06",1,-13.0,0.15,"world",false],
	"reinfect":["SA-09",1,-11.0,0.19,"world",false],
	"graze":["SA-07",2,-13.0,0.10,"world",false],
	"energy_low":["SA-08",1,-10.0,0.38,"world",false],
	"cooldown":["SA-08",1,-10.0,0.38,"world",false],
	"ability_dual":["SA-08",1,-10.0,0.38,"world",false],
	"hurt":["SA-09",0,-5.0,0.12,"world",false],
	"low_life":["SA-09",0,-8.0,0.18,"world",false],
	"warning":["SA-09",0,-9.0,0.16,"world",false],
	"failure":["SA-09",0,-4.0,0.25,"terminal",false],
	"node":["SA-10",1,-11.0,0.14,"world",true],
	"commit":["SA-10",1,-9.0,0.18,"transition",false],
	"repair":["SA-10",1,-10.0,0.18,"world",false],
	"story":["SA-11",1,-8.0,0.18,"transition",false],
	"transfer_out":["SA-11",1,-8.0,0.22,"transition",false],
	"transfer_in":["SA-11",1,-8.0,0.22,"transition",false],
	"phase":["SA-11",1,-9.0,0.23,"world",false],
	"charge":["SA-02",0,-8.0,0.18,"world",false],
	"lock":["SA-09",0,-9.0,0.18,"world",false],
	"b05":["SA-02",0,-7.0,0.29,"world",false],
	"final":["SA-11",0,-8.0,0.18,"terminal",false],
	"report":["SA-11",1,-8.0,0.18,"terminal",false],
	"ui":["SA-12",2,-17.0,0.04,"ui",false],
}

var flow
var session
var played := {}
var families := {}
var ambience_starts := {}
var ambience_id := ""
var peak_voices := 0
var voice_steals := 0
var limited := 0
var _clock := 0.0
var _last := {}
var _voices: Array[Dictionary] = []
var _streams := {}
var _ambience := AudioStreamPlayer.new()
var _modal := false
var _low_life := false
var _scan_cycle := -INF
var _spread_warned := -INF


func setup(controller) -> void:
	flow = controller
	session = flow.session
	for cue: String in CUES:
		_streams[cue] = load(DIRECTORY + cue + ".wav")
	for id: String in BEDS.values():
		var source: AudioStreamWAV = load(DIRECTORY + "amb_" + id.right(2) + ".wav")
		if source != null:
			source = source.duplicate()
			source.loop_mode = AudioStreamWAV.LOOP_FORWARD
			source.loop_end = roundi(source.get_length() * source.mix_rate)
			_streams[id] = source
	_ambience.name = "SectorAmbience"
	_ambience.bus = &"SFX"
	_ambience.volume_db = AMBIENCE_VOLUME
	add_child(_ambience)
	for i in 10:
		var spatial := i >= 6
		var player: Node
		if spatial:
			var emitter := AudioStreamPlayer3D.new()
			emitter.unit_size = 19.0
			emitter.max_distance = 70.0
			emitter.panning_strength = 0.65
			player = emitter
		else:
			player = AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		_voices.append({"player":player, "spatial":spatial, "priority":4,
			"start":0.0, "until":0.0, "scope":"", "gain":0.0, "cue":""})
	session.lifecycle.connect(_lifecycle)
	flow.resolved.connect(_recovery)


func _process(delta: float) -> void:
	_clock += delta
	var paused: bool = not flow.modal.is_empty()
	if paused and not _modal:
		_stop_scopes(["world","transition"])
	_modal = paused
	var active := voice_count()
	var critical := _voices.any(func(row): return row.until > _clock and row.priority == CRITICAL)
	_ambience.volume_db = move_toward(_ambience.volume_db, AMBIENCE_VOLUME - (8.0 if critical else 0.0), delta * 80.0)
	if active > 0:
		for voice in _voices:
			if voice.until > _clock:
				var player: Node = voice.player
				var duck := 5.0 if critical and voice.priority >= 2 else 0.0
				player.volume_db = move_toward(player.volume_db, voice.gain - duck, delta * 90.0)
	var room_exists: bool = session.active() and not flow.victory_locked and flow.failure_reason().is_empty()
	var sector: String = session.room.sector if room_exists and flow.phase != "extract" else ""
	_set_ambience(BEDS.get(sector, ""), paused)
	if room_exists and not paused and session.card == &"R3" and flow.phase == "battle":
		var deadline: float = session.mission.next_spread
		if session.grid.source_active("R3") and deadline - session.logic_seconds <= session.mission.spread_warning \
				and deadline != _spread_warned:
			_spread_warned = deadline
			_play("warning")


func voice_count() -> int:
	var count := 0
	for entry in _voices:
		if entry.until > _clock:
			count += 1
	return count


func ui_action() -> void:
	_play("ui")


func show_report() -> void:
	_stop_scopes(["world", "transition", "terminal"])
	_play("report")


func halt() -> void:
	set_process(false)
	for row in _voices:
		_stop_voice(row)
	_set_ambience("", false)
	_streams.clear()


func _set_ambience(id: String, paused: bool) -> void:
	if id != ambience_id:
		_ambience.stop()
		_ambience.stream = _streams.get(id)
		ambience_id = id
		if _ambience.stream != null:
			_ambience.play()
			ambience_starts[id] = ambience_starts.get(id, 0) + 1
	_ambience.stream_paused = paused


func _play(cue: String, point := Vector3.ZERO) -> void:
	var spec: Array = CUES[cue]
	var stream: AudioStream = _streams.get(cue)
	if stream == null:
		return
	var limiter := "ability_rejected" if spec[0] == "SA-08" else cue
	if _clock < float(_last.get(limiter, -INF)) + spec[3]:
		limited += 1
		return
	var voice := {}
	var oldest := {}
	for row in _voices:
		if row.spatial != spec[5]:
			continue
		if row.until <= _clock:
			voice = row
			break
		if row.priority >= spec[1] and (oldest.is_empty() or row.priority > oldest.priority
				or row.priority == oldest.priority and row.start < oldest.start):
			oldest = row
	if voice.is_empty():
		voice = oldest
	elif voice_count() >= VOICE_LIMIT:
		var victim := {}
		for row in _voices:
			if row.until > _clock and row.priority > spec[1] and (victim.is_empty() or row.priority > victim.priority):
				victim = row
		if victim.is_empty():
			voice = oldest
		else:
			_stop_voice(victim)
			voice_steals += 1
	if voice.is_empty():
		limited += 1
		return
	if voice.until > _clock:
		_stop_voice(voice)
		voice_steals += 1
	var player: Node = voice.player
	player.stream = stream
	player.volume_db = spec[2]
	if voice.spatial:
		player.global_position = point
	voice.merge({"priority":spec[1], "start":_clock, "until":_clock + stream.get_length(),
		"scope":spec[4], "gain":spec[2], "cue":cue}, true)
	player.play()
	_last[limiter] = _clock
	played[cue] = played.get(cue, 0) + 1
	families[spec[0]] = families.get(spec[0], 0) + 1
	peak_voices = maxi(peak_voices, voice_count())
	cue_played.emit(cue, spec[0], session.generation)


func _stop_voice(row: Dictionary) -> void:
	row.player.stop()
	row.player.stream = null
	row.until = 0.0
	row.scope = ""


func _stop_scopes(scopes: Array) -> void:
	for row in _voices:
		if row.scope in scopes:
			_stop_voice(row)


func _lifecycle(kind: StringName, _owner: int, _generation: int, _sequence: int, _step: int, _at: float) -> void:
	match kind:
		&"cleanup_started", &"frame_entered":
			_stop_scopes(["world", "transition", "terminal"])
			_last.clear()
			_low_life = false
			_scan_cycle = -INF
			_spread_warned = -INF
			if kind == &"cleanup_started":
				_set_ambience("", false)
		&"session_ready":
			session.combat.resolved.connect(_combat)
			session.resources.recorded.connect(_energy)
			session.room.gate_opened.connect(_gate_opened)


func _gate_opened(_id: String, at: Vector3) -> void:
	_play("node", at)


func _energy(event: Dictionary) -> void:
	match event.kind:
		"dash":
			if event.accepted:
				_play("dash")
			elif event.reason == "insufficient":
				_play("energy_low")
		"pulse":
			if not event.accepted:
				if event.reason == "cooldown":
					_play("ability_dual" if event.before < T.PULSE_COST else "cooldown")
				elif event.reason == "insufficient":
					_play("energy_low")
		"graze":
			if event.actual > 0.0:
				_play("graze")


func _combat(event: Dictionary) -> void:
	match event.type:
		"shot":
			if event.kind == "player":
				_play("shot")
		"enemy_volley":
			_play("enemy", event.position)
		"target_hit":
			_play("hit" if event.amount > 0 else "block", event.position)
		"core_block":
			_play("block", event.position)
		"exit":
			if event.reason == "wall" and event.kind == "player":
				_play("wall", event.position)
		"cancel":
			_play("cancel", (event.position + event.other_position) * 0.5)
		"target_death":
			# The core has its own final_root_released cue after victory locks.
			if event.target != "PANDA CORE":
				_play("fragment", session.combat.targets[event.target].point)
		"pulse":
			_play("pulse")
		"infection_pulse":
			if not event.change.changed.is_empty():
				_play("clean")
		"reinfection":
			if not event.change.changed.is_empty():
				_play("reinfect")
		"damage":
			if event.hp > 0:
				var low: bool = event.hp == 1
				_play("low_life" if low and not _low_life else "hurt")
				_low_life = low
		"death":
			_failure()
		"node_hit":
			_play("warning" if event.integrity in [1,2] else "node", session.room.get_node("Cleaner").global_position)
		"function_claimed":
			_low_life = event.hp == 1
			_play("repair")
		"mission_terminal":
			if event.reason == "node_destroyed":
				_failure()
		"boss_phase", "boss_unshielded":
			_play("phase")
		"boss_action":
			_boss_action(event)


func _boss_action(event: Dictionary) -> void:
	match event.module:
		"charge": _play("charge")
		"lock": _play("lock")
		"B05":
			if not event.shots.is_empty() and _scan_cycle != event.cycle:
				_scan_cycle = event.cycle
				_play("b05")
		_:
			if not event.shots.is_empty():
				_play("enemy", Vector3(0, 0.4, -2))


func _failure() -> void:
	_stop_scopes(["world", "transition"])
	_set_ambience("", false)
	_play("failure")


func _recovery(kind: StringName, generation: int, _at: float, detail: Dictionary) -> void:
	if generation != session.generation:
		return
	match kind:
		&"battle_started": session.deployment.changed.connect(_deployment)
		&"checkpoint_committed":
			_low_life = detail.hp == 1
			_play("commit")
		&"checkpoint_restored": _play("transfer_in")
		&"support_offline": _play("story")
		&"transfer_departure":
			_stop_scopes(["world", "transition"])
			_set_ambience("", false)
			_play("transfer_out")
		&"transfer_arrival": _play("transfer_in")
		&"core_activation": _play("phase")
		&"victory_locked":
			_stop_scopes(["world", "transition"])
			_set_ambience("", false)
		&"final_root_released": _play("final")


func _deployment(event: Dictionary) -> void:
	match event.type:
		"warning": _play("warning", event.point)
		"activated": _play("node", event.point)
		"unprotect": _play("node", session.combat.targets[event.key].point)
