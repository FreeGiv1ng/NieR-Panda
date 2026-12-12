extends SceneTree

# Isolate the production 3D mixer at the M-room camera pose. No save or
# external recordings. Run at wall-clock speed so the audio thread can mix.
const Mixer := preload("res://scripts/presentation/campaign_audio.gd")
const EVENTS := {
	"hit":{"type":"target_hit", "amount":1, "position":Vector3.ZERO},
	"wall":{"type":"exit", "reason":"wall", "kind":"player", "position":Vector3.ZERO},
	"fragment":{"type":"target_death", "target":"enemy"},
}

class TestSession extends RefCounted:
	signal lifecycle
	var generation := 1
	var combat := {"targets":{"enemy":{"point":Vector3.ZERO}, "PANDA CORE":{"point":Vector3.ZERO}}}
	func active() -> bool:
		return false

class TestFlow extends RefCounted:
	signal resolved
	var session := TestSession.new()
	var modal := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 33.378619, 15.385837)
	camera.rotation_degrees.x = -68.0
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, "SFX")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(bus, capture)
	var mixer := Mixer.new()
	root.add_child(mixer)
	mixer.setup(TestFlow.new())
	mixer.set_process(false)
	await physics_frame
	var passed := true
	for cue: String in EVENTS:
		capture.clear_buffer()
		mixer._combat(EVENTS[cue])
		mixer._combat(EVENTS[cue])
		var voice := mixer._voices.filter(func(row): return row.cue == cue and row.until > mixer._clock)
		if voice.size() != 1 or mixer.played.get(cue, 0) != 1:
			push_error(cue + " playback or rate limit")
			passed = false
			continue
		var gain: float = voice[0].gain
		await create_timer(0.40).timeout
		var peak := 0.0
		for frame in capture.get_buffer(capture.get_frames_available()):
			peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
		mixer._play("warning")
		mixer._process(0.02)
		var ducked: float = voice[0].player.volume_db
		var ok: bool = peak > db_to_linear(-36.0) and peak < db_to_linear(-12.0) \
			and is_equal_approx(ducked, gain - 1.8) and voice[0].priority == (3 if cue == "wall" else 2)
		print("PASS " if ok else "FAIL ", cue, " gain_db=", gain,
			" peak_dbfs=", linear_to_db(peak), " warning_20ms_db=", ducked)
		passed = passed and ok
		mixer._stop_scopes(["world"])
		mixer._process(1.0)
		await create_timer(0.15).timeout
	mixer._combat({"type":"target_death", "target":"PANDA CORE"})
	var excluded := mixer.voice_count() == 0
	print("PASS " if excluded else "FAIL ", "PANDA CORE excludes ordinary death cue")
	mixer.halt()
	mixer.free()
	AudioServer.remove_bus(bus)
	quit(int(not (passed and excluded)))
