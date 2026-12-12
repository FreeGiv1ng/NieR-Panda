extends "res://tools/p5_wave1/route.gd"

const Drain := preload("res://tools/p5_wave2/audio_drain.gd")

var shown := {}
var first_position := Vector2.INF
var max_distance := 0.0
var faults := {}


func teaching() -> bool:
	key(KEY_ESCAPE)
	if not press_button("当前任务"):
		return false
	check("暂停可查询任务且隐藏随动提示", ui.page == "task" and "WASD" in ui._body.text and not ui.guide.visible)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	# Resuming a modal can precede the first HUD draw by more than one physics tick.
	for i in 8:
		await tick()
		if shown.has("移动"):
			break
	await tick(Vector2.UP)
	await tick(Vector2.DOWN)
	await tick()
	return await super.teaching()


func checkpoint() -> bool:
	await process_frame
	check("正常教学显示接管提示时已选第二轨", ui.page == "story" and ui._body.text == ui.TAKEOVER
		and not s.grid.story_complete() and campaign.music.track == "MUSIC-02")
	return await super.checkpoint()


func tick(move := Vector2.ZERO, aim := Vector3.ZERO, fire := false, dash := false, pulse := false) -> void:
	# Delay the first dash to exercise the T2 prompt.
	await super.tick(move, aim, fire, dash and s.card != &"T1", pulse)
	var line = ui.guide
	if ui._objective.visible or ui._hint.visible:
		faults.duplicate = where()
	if not line.visible:
		return
	if not ui.page.is_empty() or s.suspended:
		faults.modal = where()
	var label: String = line.caption
	shown[label] = line.key_text
	if label == "传输" and not flow.can_transfer():
		faults.portal = where()
	if label != "净化文件":
		return
	var cleaner: Node3D = s.room.get_node("Cleaner")
	var target: Vector2 = s.room.camera.unproject_position(cleaner.global_position + Vector3.UP * 0.58)
	if target.distance_to(line.origin) > 0.1 or not Rect2(Vector2.ZERO, line.size).encloses(line.panel):
		faults.projection = where()
	var here := Vector2(cleaner.position.x, cleaner.position.z)
	if s.card != &"R1" or s.grid.progress("R1") != 0.0 or s.resources.energy < 30 or s.resources.pulse_ready > s.logic_seconds \
			or not ui.FILES.any(func(id): return here.distance_to(Vector2(s.grid.zones[id].center)) <= 4.5):
		faults.unavailable = where()
	if not first_position.is_finite():
		first_position = line.origin
		_capture("guide-purify")
	max_distance = maxf(max_distance, line.origin.distance_to(first_position))


func play() -> bool:
	if journal:
		journal.close()
		journal = null
	connect_main()
	var reached := await campaign_entry() and await transfer() and await r1(false)
	check("接管、CP-01 和跨区传输后第二轨不重新选择", campaign.music.track == "MUSIC-02"
		and campaign.music.selections.get("MUSIC-02") == 1)
	var expected := {"移动":"WASD", "射击":"左键", "闪避":"空格", "修复并记录":"E", "传输":"E", "净化文件":"右键"}
	check("首用、检查点与传输提示绑定正确按键", expected.keys().all(func(k): return shown.get(k) == expected[k]), shown)
	check("首次净化随动且仅在可用时显示，暂停和传输中无重复提示", max_distance > 20 and faults.is_empty(),
		{"movement_px":max_distance, "faults":faults})
	check("净化成功后收起，各教学提示限时五秒", ui._seen.has("purify") and not ui.guide.visible
		and ui._shown_seconds.values().all(func(seconds): return seconds <= 5.02), ui._shown_seconds)
	campaign._open_software()
	await Drain.run(self, campaign)
	return reached
