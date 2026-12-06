extends AudioStreamPlayer

# This contract is scoped to the one original diagnostic fixture.
const SAMPLE := "res://scenes/visual_tests/p2_f/audio/f5-tone.wav"
const ID := "P2F-SINE-01"
const DIGEST := "455b175a65c7ef9f052be797060fff7ea201cf9db557e74c19c608052d0a2290"
var selected := "silent"
var decisions: Array[Dictionary] = []
var starts := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func candidate(path: String) -> Dictionary:
	return {"id": ID, "allowed": true, "sha256": DIGEST, "path": path}


func load_sources(builtin: Dictionary, external: Dictionary) -> void:
	stop()
	stream = null
	selected = "silent"
	decisions.clear()
	for entry in [["builtin", builtin], ["external", external]]:
		var item: Dictionary = entry[1]
		var reason := ""
		var source: AudioStreamWAV
		if item.get("id") != ID:
			reason = "identity"
		elif item.get("allowed") != true:
			reason = "permission"
		elif not FileAccess.file_exists(item.path):
			reason = "missing"
		elif item.get("sha256") != DIGEST or FileAccess.get_sha256(item.path) != DIGEST:
			reason = "digest"
		else:
			# Decode the exact bytes authenticated above, including external local WAVs.
			source = AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(item.path))
			if source == null or source.get_length() <= 0.0:
				reason = "decode"
		decisions.append({"slot": entry[0], "result": "accepted" if reason.is_empty() else reason})
		if source:
			source.loop_mode = AudioStreamWAV.LOOP_FORWARD
			source.loop_begin = 0
			source.loop_end = roundi(source.get_length() * source.mix_rate)
			stream = source
			selected = entry[0]
			play()
			starts += 1
			break
