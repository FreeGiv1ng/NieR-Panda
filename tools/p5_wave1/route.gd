extends "res://tools/p4_h/route.gd"

const Settings := preload("res://scripts/ui/purge_settings.gd")
const Store := preload("res://scripts/recovery/checkpoint_store.gd")

class ConflictStore extends Store:
	var deny_kind: String
	var armed := true

	func write_slot(snapshot: Dictionary, fingerprint: String) -> Dictionary:
		if armed and snapshot.kind == deny_kind:
			return super.write_slot(snapshot, "conflicting-generation")
		return super.write_slot(snapshot, fingerprint)

var _captures := {}
var _draw_intervals := PackedInt64Array()
var _last_draw := 0


func create_campaign() -> Node:
	var game := super.create_campaign()
	game.show_formal_software = true
	game.settings_profile = folder.path_join("settings.cfg")
	return game


func campaign_entry() -> bool:
	if not check("空槽软件入口与禁用状态", not s.active() and campaign.desktop.visible
			and not _entry("开始新游戏").disabled and _entry("继续游戏").disabled and _entry("查看查杀报告").disabled):
		return false
	_entry("设置").pressed.emit()
	var settings = campaign.settings
	settings.volume(1, 37)
	settings.volume(2, 0)
	var settings_ok: bool = settings.save() == OK and AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX"))
	var reread := Settings.new(root, campaign.settings_profile)
	settings_ok = settings_ok and reread.levels[1] == 37 and reread.levels[2] == 0 and flow.slot_info().state == "empty"
	settings_ok = settings_ok and settings.defaults() == OK and settings.levels[1] == 80
	if not check("音量总线、独立写入读回与恢复默认", settings_ok):
		return false
	if DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_WINDOWED
		root.borderless = true
		root.size = Vector2i(1920, 1080)
		root.position = (DisplayServer.screen_get_size() - root.size) / 2
		RenderingServer.frame_post_draw.connect(_record_draw)
		await _capture("02-settings")
	key(KEY_ESCAPE)
	await _capture("01-desktop")
	_entry("开始新游戏").pressed.emit()
	await process_frame
	var opening_ok: bool = s.card == &"T1" and s.suspended and ui.page == "initialization" and not campaign.desktop.visible
	await _capture("03-initialization")
	while ui.page == "initialization":
		await process_frame
	if not check("首次真实载入 T1 并交还控制", opening_ok and not s.suspended and ui.page.is_empty()):
		return false
	key(KEY_ESCAPE)
	await _capture("04-pause")
	if not check("主动暂停战斗", s.suspended and ui.page == "pause"):
		return false
	key(KEY_ESCAPE)
	return await teaching() and await checkpoint()


func checkpoint() -> bool:
	await process_frame
	if not check("CORRUPTION 来自实际支持中断", ui.page == "story" and s.suspended
			and s.card == &"STORY" and not s.grid.story_complete()):
		return false
	await _capture("05-corruption")
	return await super.checkpoint()


func save_at(id: String, reject_write := false, abandon := false) -> bool:
	if id == "CP-01":
		var original = flow.store
		var conflict := ConflictStore.new(slot)
		conflict.deny_kind = "checkpoint"
		flow.store = conflict
		var before := state_before_save()
		key(KEY_E)
		var protected: bool = state_before_save() == before and ui.page.is_empty() and "记录失败" in ui._checkpoint_notice
		flow.store = original
		if not check("CP-01 发布拒绝后的非模态提示、原状态和重试资格", protected and flow.can_checkpoint() == id):
			return false
	return await super.save_at(id, reject_write, abandon)


func drive_combat(die_in: int) -> bool:
	if die_in != 0:
		return await super.drive_combat(die_in)
	var conflict := ConflictStore.new(slot)
	conflict.deny_kind = "completed"
	flow.store = conflict
	var before: Dictionary = flow.slot_info()
	if not await super.drive_combat(die_in):
		return false
	await wait_for_report()
	var world: Dictionary = s.grid.snapshot()
	var hp: int = s.combat.hp
	if not check("真实胜利及根净化独立于完成档发布", not flow.completion_saved and flow.slot_info() == before
			and not s.grid.infected("B.ROOT") and terminal_events == {"victory_locked":1,"final_root_released":1}
			and campaign.desktop.screen == "report" and _entry("重试保存完成记录") != null):
		return false
	await _capture("10a-report-pending")
	conflict.armed = false
	_entry("重试保存完成记录").pressed.emit()
	return check("终局重写仅执行一次持久化", flow.completion_saved and flow.slot_info().generation == before.generation + 1
			and terminal_events == {"victory_locked":1,"final_root_released":1,"completion_recorded":1}
			and world == s.grid.snapshot() and hp == s.combat.hp)


func wait_for_report() -> void:
	for i in 660:
		if campaign.desktop.screen == "report":
			break
		await process_frame


func verify_completed(omit_optional: bool) -> bool:
	if not await super.verify_completed(omit_optional):
		return false
	if not check("真实胜利进入正式报告", campaign.desktop.visible and campaign.desktop.screen == "report"):
		return false
	await _capture("10-report")
	var account = s.resources
	var prior: WeakRef = weakref(s.room)
	_entry("返回查杀中心").pressed.emit()
	await process_frame
	if not check("返回软件释放房间和资源账号，完成档禁用继续", not s.active() and not account.active
			and prior.get_ref() == null and _entry("继续游戏").disabled and not _entry("查看查杀报告").disabled):
		return false
	_entry("查看查杀报告").pressed.emit()
	return check("由真实完成档重开正式报告", campaign.desktop.screen == "report")


func record() -> void:
	if not s.active():
		return
	super.record()
	if DisplayServer.get_name() == "headless" or not s.active() or flow.phase != "battle":
		return
	var label: String = {"R3":"06-R3", "R5":"07-R5", "R5-S":"08-R5-side", "B":"09-core"}.get(str(s.card), "")
	if not label.is_empty() and not _captures.has(label):
		_capture(label)


func tick(move := Vector2.ZERO, aim := Vector3.ZERO, fire := false, dash := false, pulse := false) -> void:
	await super.tick(move, aim, fire, dash, pulse)
	if DisplayServer.get_name() != "headless" and ui.page == "failure" and not _captures.has("08b-failure"):
		await _capture("08b-failure")


func _entry(caption: String) -> Button:
	return campaign.desktop.entries.get(caption)


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_captures[label] = true
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png(folder.path_join(label + ".png"))


func _record_draw() -> void:
	var now := Time.get_ticks_usec()
	if _last_draw > 0 and is_instance_valid(s) and s.active() and s.card == &"B" and flow.phase == "battle" and _draw_intervals.size() < 900:
		_draw_intervals.append(now - _last_draw)
	_last_draw = now


func play() -> bool:
	var passed := await super.play()
	if DisplayServer.get_name() != "headless":
		var spans := Array(_draw_intervals)
		var file := FileAccess.open(folder.path_join("frames.json"), FileAccess.WRITE)
		file.store_line(JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),
			"renderer":RenderingServer.get_current_rendering_method(), "msaa":root.msaa_3d,
			"screen":str(DisplayServer.screen_get_size()), "window":str(root.size),
			"scale": DisplayServer.screen_get_scale(), "dpi":DisplayServer.screen_get_dpi(),
			"boss_draw_intervals_us":spans}))
	return passed
