extends SceneTree

# Only the QA harness goes into this separate pack. The production PCK is mounted at runtime.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var pack := PCKPacker.new()
	if pack.pck_start(args[0]) != OK:
		quit(1)
		return
	for line in FileAccess.get_file_as_string(args[1]).split("\n", false):
		var entry := line.trim_suffix("\r").split("\t")
		if pack.add_file("res://" + entry[0], entry[1]) != OK:
			quit(2)
			return
	quit(pack.flush())
