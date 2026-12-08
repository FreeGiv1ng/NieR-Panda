extends SceneTree

const RATE := 48000
const PATH := "res://assets/audio/purge"

# seconds, start/end Hz, modulation amount, noise, optional second frequency.
const SOUNDS := {
	"shot":[0.072,590,240,0.15,0.12,0],
	"enemy":[0.105,148,256,0.28,0.10,0],
	"hit":[0.067,195,113,0.22,0.14,390],
	"block":[0.076,460,280,0.11,0.14,700],
	"wall":[0.053,210,100,0.03,0.28,0],
	"cancel":[0.100,610,910,0.19,0.16,390],
	"fragment":[0.145,293,108,0.24,0.41,0],
	"dash":[0.185,320,690,0.21,0.30,0],
	"pulse":[0.315,131,365,0.26,0.13,262],
	"clean":[0.210,340,675,0.16,0.07,510],
	"reinfect":[0.27,249,141,0.24,0.25,113],
	"graze":[0.095,740,980,0.14,0.04,0],
	"energy_low":[0.192,390,141,0.18,0.013,0],
	"cooldown":[0.200,310,370,0.15,0.012,0],
	"ability_dual":[0.250,370,146,0.14,0.013,0],
	"hurt":[0.165,218,88,0.30,0.19,132],
	"low_life":[0.280,250,189,0.27,0.15,130],
	"warning":[0.32,185,301,0.20,0.055,0],
	"failure":[0.72,220,62,0.31,0.16,129],
	"node":[0.19,320,580,0.16,0.06,490],
	"commit":[0.41,196,515,0.13,0.045,294],
	"repair":[0.30,310,622,0.12,0.055,412],
	"story":[0.58,136,74,0.26,0.36,240],
	"transfer_out":[0.44,175,535,0.21,0.14,260],
	"transfer_in":[0.44,520,215,0.18,0.12,320],
	"phase":[0.48,82,260,0.35,0.20,164],
	"charge":[0.285,122,331,0.29,0.13,0],
	"lock":[0.24,354,334,0.21,0.04,428],
	"b05":[0.39,107,81,0.45,0.37,156],
	"final":[1.29,97,240,0.16,0.13,195],
	"report":[0.55,294,494,0.13,0.03,370],
	"ui":[0.065,538,474,0.06,0.025,0],
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH))
	for key: String in SOUNDS:
		if not _write(key, _effect(key, SOUNDS[key])):
			quit(1)
			return
	for sector in 4:
		if not _write("amb_%02d" % (sector + 1), _bed(sector)):
			quit(1)
			return
	print("PURGE generated ", SOUNDS.size() + 4, " original PCM signals")
	quit()


func _effect(key: String, patch: Array) -> PackedByteArray:
	var signal_data := PackedByteArray()
	var sample_count := int(patch[0] * RATE)
	signal_data.resize(sample_count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var phase := 0.0
	var noise := 0.0
	for i in sample_count:
		var t := i / float(RATE)
		var p := i / float(sample_count)
		phase += TAU * lerpf(patch[1], patch[2], p) / RATE
		noise = lerpf(noise, rng.randf_range(-1, 1), 0.28)
		var modulation: float = patch[3] * sin(TAU * (18 if key == "b05" else 47) * t)
		var tone := sin(phase) * 0.57 + sin(phase * 2.0 + modulation) * 0.20
		var secondary: float = sin(TAU * patch[5] * t) * 0.14 if patch[5] > 0 else 0.0
		var envelope := smoothstep(0.0, minf(0.012, patch[0] * 0.15), t) * pow(1 - p, 1.7)
		if key in ["cooldown","ability_dual"]:
			envelope *= 1.0 - 0.92 * (smoothstep(0.35, 0.44, p) - smoothstep(0.51, 0.62, p))
		var sample: float = (tone * (1 + modulation) + noise * patch[4] + secondary) * envelope * 0.67
		signal_data.encode_s16(i * 2, roundi(sample * 32767.0))
	return signal_data


func _bed(sector: int) -> PackedByteArray:
	var seconds := 2.0
	var sample_count := int(RATE * seconds)
	var signal_data := PackedByteArray()
	signal_data.resize(sample_count * 2)
	var lows := [59.0, 73.5, 67.0, 51.5]
	var rates := [0.5, 1.0, 2.0, 1.5]
	for i in sample_count:
		var t := i / float(RATE)
		var low: float = lows[sector] * TAU * t
		var blend := 0.55 + 0.45 * cos(TAU * rates[sector] * t)
		var texture := sin(low) * 0.25 + sin(3.0 * low) * 0.09 + sin(5.0 * low) * 0.04
		signal_data.encode_s16(i * 2, roundi(texture * blend * 16384.0))
	return signal_data


func _write(key: String, signal_data: PackedByteArray) -> bool:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = signal_data
	return stream.save_to_wav(PATH.path_join(key + ".wav")) == OK
