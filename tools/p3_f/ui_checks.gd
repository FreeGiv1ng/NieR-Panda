extends SceneTree

var lab: Node
var rows := []
var errors := []

func _initialize() -> void:
	run.call_deferred()

func check(label: String, ok: bool) -> void:
	rows.append({"label":label,"ok":ok})
	if not ok:
		errors.append(label)

func labels() -> Array:
	return lab.ui._buttons.get_children().map(func(button): return button.text)

func click(label: String) -> bool:
	for button: Button in lab.ui._buttons.get_children():
		if button.text == label:
			button.pressed.emit()
			return true
	return false

func run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	lab = load("res://tools/p3_f/lab.tscn").instantiate()
	lab.lab_root = out.path_join("slot")
	root.add_child(lab)
	var flow = lab.flow
	flow.pause()
	lab.ui._pause_page()
	click("新游戏")
	check("T1 is the only new-game route before learning", labels() == ["从 T1 开始","返回"])
	click("从 T1 开始")
	for i in 4:
		await physics_frame
	check("new game from controls enters T1 with fresh health",lab.session.card == &"T1" and lab.session.combat.hp == 5)
	check("T1 succeeds in the empty roster trial",lab.advance())
	for i in 4:
		await physics_frame
	check("T2 succeeds and independently records the teaching mark",lab.advance() and flow.tutorial_completed())
	flow.pause()
	lab.ui._pause_page()
	click("新游戏")
	check("completed teaching enables explicit skip", "跳过已完成教学" in labels())
	click("跳过已完成教学")
	check("skipped tutorial returns to necessary story and CP-01", lab.session.card == &"STORY" and lab.session.grid.story_complete() and not lab.session.grid.access_ready("P-01"))
	# A real neutral-space enemy projectile crosses the player center.
	var target: Vector3 = lab.session.room.get_node("Cleaner").position + Vector3.UP*0.58
	lab.session.combat.spawn_shot("n",target + Vector3.FORWARD,Vector3.BACK,lab.session.logic_seconds,5.0,6,2.0)
	for i in 35:
		await physics_frame
	await process_frame
	check("lethal shot shows player failure, no checkpoint yet",lab.ui.page == "failure" and "EXECUTION FAILED" in lab.ui._title.text and labels() == ["新游戏"])
	click("新游戏")
	click("返回")
	check("cancel new game returns to actual defeat",lab.ui.page == "failure")
	var f := FileAccess.open(out.path_join("ui-checks.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"assertions":rows,"failures":errors},"  "))
	f.close()
	lab.free()
	quit(1 if errors else 0)
