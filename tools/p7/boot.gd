extends Node

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var tree := get_tree()
	var base := OS.get_executable_path().get_base_dir()
	if not OS.has_feature("release") or not ProjectSettings.load_resource_pack(base.path_join("NieR-Panda.pck")):
		tree.quit(2)
		return
	var script: Script = load("res://tools/" + {
		"formal":"p6_env/background.gd", "readback":"p5_wave2/route.gd",
		"verify":"p7/check.gd"}[args[2]])
	if script == null or not script.can_instantiate():
		tree.quit(3)
		return
	tree.set_script(script)
	tree.call("_initialize")
	queue_free()
