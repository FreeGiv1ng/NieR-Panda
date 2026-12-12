extends "res://tools/p5_wave1/route.gd"

const Practice := preload("res://tools/p5_wave1/practice.gd")
const AudioDrain := preload("res://tools/p5_wave2/audio_drain.gd")


func play() -> bool:
	if not check("仅在独立输出目录内创建新的试档", slot == folder.path_join("slot")
			and not DirAccess.dir_exists_absolute(slot) and not DirAccess.dir_exists_absolute(slot + ".hold")):
		return false
	if not check("复制实际发布的 CP-BOSS 独立试档", Practice.copy_record(slot, "core")):
		return false
	campaign._open_software()
	_entry("继续游戏").pressed.emit()
	var saved: Dictionary = flow.slot_info()
	if not await enter_arena() or not await drive_combat(1):
		return false
	var dead_generation: int = s.generation
	var dead_room: WeakRef = weakref(s.room)
	var old_account = s.resources
	if not await _close_window() or not press_button("取消"):
		return false
	check("W1-R02 真实死亡取消退出保留失败界面",
		ui.page == "failure" and flow.failure_reason() == "player_dead" and s.combat.hp == 0
		and s.generation == dead_generation and not s.is_physics_processing(), _state())
	var record := slot.path_join(Store._name(saved.generation)).path_join(Store.RECORD)
	if not check("暂移隔离试档记录以触发真实读取失败", DirAccess.rename_absolute(record, record + ".hold") == OK):
		return false
	var attempted := press_button("重新执行")
	var failed_state := _state()
	check("W1-R03 拒绝恢复保留失败、反馈和当前房间",
		attempted and ui.page == "failure" and ui._feedback.visible and not flow.last_error.is_empty()
		and s.generation == dead_generation and dead_room.get_ref() == s.room
		and flow.failure_reason() == "player_dead" and s.combat.hp == 0, failed_state)
	if not check("恢复试档二进制且指纹一致", DirAccess.rename_absolute(record + ".hold", record) == OK
			and flow.slot_info() == saved):
		return false
	if not press_button("重新执行"):
		return false
	check("有效恢复保留六格、存档并解绑旧会话", s.card == &"ACCESS" and s.generation > dead_generation
		and s.combat.hp == saved.snapshot.hp and s.combat.max_hp == 6 and ui.page.is_empty()
		and dead_room.get_ref() == null and not old_account.active and flow.slot_info() == saved, _state())
	if not await _close_window() or not press_button("取消"):
		return false
	var old_pos := pos()
	for i in 12:
		await tick(Vector2.RIGHT)
	if not check("W1-R01 恢复后未经 Esc 直接关闭并取消，正常移动且无旧失败窗口",
			ui.page.is_empty() and flow.failure_reason().is_empty() and not s.suspended and s.combat.hp > 0
			and pos().x > old_pos.x + 0.5, _state()):
		return false
	key(KEY_ESCAPE)
	var generation: int = s.generation
	if not await _close_window() or not press_button("取消"):
		return false
	check("普通 Esc 暂停取消退出后仍暂停", ui.page == "pause" and s.suspended and s.generation == generation, _state())
	key(KEY_ESCAPE)
	if not await enter_arena() or not await drive_combat(1):
		return false
	if not await _missing_directory(saved) or not press_button("重新执行"):
		campaign._open_software()
		await AudioDrain.run(self, campaign)
		return false
	var passed := check("同一进程再次真实死亡、重新执行并继续", ui.page.is_empty() and not s.suspended
		and flow.failure_reason().is_empty() and s.generation > generation and s.card == &"ACCESS"
		and s.combat.hp == saved.snapshot.hp and s.combat.max_hp == 6 and flow.slot_info() == saved, _state())
	old_pos = pos()
	for i in 12:
		await tick(Vector2.RIGHT)
	check("P5-W2-01 CP-BOSS 恢复后重新移动，原档未改写",
		pos().x > old_pos.x + 0.5 and ui.page.is_empty() and flow.slot_info() == saved, _state())
	campaign._open_software()
	await AudioDrain.run(self, campaign)
	return passed


func _missing_directory(saved: Dictionary) -> bool:
	var generation: int = s.generation
	var room: WeakRef = weakref(s.room)
	var held := slot + ".hold"
	if not check("P5-W2-01 暂移整个隔离试档目录", DirAccess.rename_absolute(slot, held) == OK):
		return false
	var rejected: bool = press_button("重新执行") and ui._feedback.visible and not flow.last_error.is_empty()
	var feedback: String = ui._feedback.text
	check("P5-W2-01 空槽拒绝恢复且保留死态", rejected and flow.slot_info().state == "empty"
		and ui.page == "failure" and s.generation == generation and room.get_ref() == s.room
		and flow.failure_reason() == "player_dead" and s.combat.hp == 0, _state())
	var cancelled := await _close_window() and press_button("取消")
	var buttons := []
	for button: Button in ui._buttons.get_children():
		if button.is_visible_in_tree() and not button.disabled:
			buttons.append(button.text)
	var state := _state()
	state.buttons = buttons
	state.slot_state = flow.slot_info().state
	var retained := check("P5-W2-01 取消退出仍可重新执行，未创建替代档",
		cancelled and ui.page == "failure" and ui._feedback.visible and ui._feedback.text == feedback
		and "重新执行" in buttons and s.generation == generation and room.get_ref() == s.room
		and flow.failure_reason() == "player_dead" and not DirAccess.dir_exists_absolute(slot), state)
	# Restore the fixture even when the regression is reproduced.
	return check("P5-W2-01 恢复原目录，记录与指纹一致",
		DirAccess.rename_absolute(held, slot) == OK and flow.slot_info() == saved) and retained


func _state() -> Dictionary:
	return {"room":s.card, "page":ui.page, "generation":s.generation, "failure":flow.failure_reason(),
		"suspended":s.suspended, "hp":s.combat.hp, "max_hp":s.combat.max_hp, "position":pos(),
		"feedback":ui._feedback.text, "dpi":DisplayServer.screen_get_dpi()}


func _close_window() -> bool:
	if DisplayServer.get_name() == "Windows":
		var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
		var command := "$window = [IntPtr]%d\n" % handle + FileAccess.get_file_as_string("res://tools/p5_wave2/close_window.ps1")
		var output := []
		var encoded := Marshalls.raw_to_base64(command.to_utf16_buffer())
		var code := OS.execute("powershell.exe", ["-NoProfile", "-EncodedCommand", encoded], output, true)
		if not check("Windows 向正式原生窗口发送 WM_CLOSE", code == 0, [handle, code, output]):
			return false
		for i in 30:
			if ui.page == "return_confirm":
				break
			await process_frame
	else:
		campaign.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	return check("正式退出确认已打开", ui.page == "return_confirm", _state())
