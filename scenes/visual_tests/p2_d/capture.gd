extends SceneTree
## 图形模式，最后一个参数为新的输出目录。保存 SubViewport 原像素。

const SCENE := preload("res://scenes/visual_tests/p2_d/inspection.tscn")
const FPS := 60
# 文件名、试件、变体、诊断速度。
const CLIPS := [
	["enemy", 1, 0, 1.0], ["impacts", 2, 0, 1.0], ["gate", 3, 0, 1.0],
	["dash", 4, 1, 1.0], ["dash-slow", 4, 1, 0.25],
	["spawn", 5, 0, 1.0], ["transfer", 6, 0, 1.0], ["death", 7, 0, 1.0],
	["combined", 8, 0, 1.0], ["region", 9, 0, 1.0],
	["forward", 4, 0, 1.0], ["diagonal", 4, 2, 1.0], ["strafe", 4, 3, 1.0],
	["wall", 4, 4, 1.0], ["repeat", 4, 5, 1.0]]


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("需要图形设备和新的输出目录")
		quit(1)
		return
	var out := args[0]
	var showpiece := SCENE.instantiate()
	root.add_child(showpiece)
	showpiece.automatic = false
	var stage: SubViewport = showpiece.stage
	var records := []
	for spec in CLIPS:
		if args.size() > 1 and spec[0] not in args.slice(1):
			continue
		var folder := out.path_join(spec[0])
		if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder) != OK:
			push_error("帧目录须为新目录")
			quit(1)
			return
		showpiece.show_reference = spec[0] == "dash-slow"
		showpiece.select_demo(spec[1], spec[2])
		showpiece.hud.set_reticle(Vector2(1150, 580))
		var speed: float = spec[3]
		var frames := ceili(showpiece.end_time() * FPS / speed) + 1
		for frame in frames:
			var target := minf(frame * speed / FPS, showpiece.end_time())
			showpiece.advance_time(maxf(0, target - showpiece.elapsed))
			await process_frame
			await RenderingServer.frame_post_draw
			var pixels := stage.get_texture().get_image()
			if pixels.save_png(folder.path_join("%04d.png" % frame)) != OK:
				push_error("无法保存画面")
				quit(1)
				return
		records.append({"clip":spec[0], "case":spec[1], "variant":spec[2],
			"frames":frames, "capture_fps":FPS, "time_scale":speed, "diagnostics":showpiece.show_reference})
		print("P2D_CLIP ", records.back())
	if records.is_empty():
		push_error("未选中有效的试件")
		quit(1)
		return
	var manifest := FileAccess.open(out.path_join("capture.json"), FileAccess.WRITE)
	manifest.store_string(JSON.stringify(records, "  ") + "\n")
	quit()
