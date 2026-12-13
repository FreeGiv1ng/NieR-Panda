extends "res://tools/p6/retries.gd"

# Exercise the upstream checkpoints with real failures. Keep simulation steps,
# synchronous UI recovery time and the mission clock in separate fields.
var segments := []
var last_death := -INF


func record() -> void:
	super.record()
	if segments.is_empty() or flow.phase != "battle":
		return
	var current: Dictionary = segments.back()
	if current.has("end_step"):
		return
	var card := str(s.card)
	current.battle_steps[card] = current.battle_steps.get(card, 0) + 1
	if card == "R5" and live_count() == 0:
		current.no_live_steps += 1


func combat_event(event: Dictionary) -> void:
	super.combat_event(event)
	if s.card == &"R5" and event.type == "target_death":
		last_death = event.time


func press_button(caption: String) -> bool:
	if caption != "重新执行":
		return super.press_button(caption)
	var before: Dictionary = flow.slot_info()
	var failure := where()
	var reason: String = flow.failure_reason()
	var start := Time.get_ticks_usec()
	if not super.press_button(caption):
		return false
	var elapsed := Time.get_ticks_usec() - start
	if not segments.is_empty() and not segments.back().has("end_step"):
		segments.back().end_step = steps
	var row := {"failed":failure, "reason":reason, "checkpoint":before.snapshot.checkpoint,
		"resume":where(), "hp":s.combat.hp, "dispatch_us":elapsed, "start_step":steps,
		"battle_steps":{}, "no_live_steps":0}
	segments.append(row)
	return check("重试实际读回并在同次输入交还控制", not s.suspended and ui.page.is_empty()
		and s.combat.hp == before.snapshot.hp and s.grid.snapshot() == before.snapshot.world
		and flow.slot_info() == before, row)


func _replay() -> bool:
	connect_main()
	route_name = "suppress"
	tactic = "kill"
	if not await campaign_entry() or not await through_data(true) or not await die_and_retry():
		return false
	if not await through_data(false):
		return false
	var save: Dictionary = flow.slot_info().snapshot
	if not check("跳点失败回 CP-01，重过 R1 至 R3 后以 1 HP 修复至 3/5",
			segments.size() == 1 and segments[0].checkpoint == "CP-01" and save.checkpoint == "CP-02"
			and save.hp == 3 and save.max_hp == 5, where()):
		return false
	if not await approach_guard(true) or not await lose_node() or not press_button("重新执行"):
		return false
	observe_room()
	for n in 2:
		if not await reload_and_verify() or not await approach_guard(true):
			return false
		last_death = -INF
		if not await fight_waves():
			return false
		var row: Dictionary = segments.back()
		row.end_step = steps
		row.guard = {"begin":entered_at, "last_death":last_death, "terminal":s.mission.terminal_at,
			"duration":s.mission.terminal_at - entered_at, "end_step":steps, "hp":s.combat.hp,
			"integrity":s.mission.integrity}
		if not check("重打守护三波，最后威胁消失即成功", row.checkpoint == "CP-02"
				and s.mission.terminal_at == last_death and row.hp == 3, row):
			return false
		if n == 0 and (not await cp03_approach(true) or not await death_retry("CP-02")):
			return false
	return check("三次重试分别覆盖上游阵亡、节点毁坏和跳过 CP-03", segments.size() == 3
		and segments[1].reason == "node_destroyed" and segments[2].failed[0] == "R6", segments)


func play() -> bool:
	if journal:
		journal.close()
		journal = null
	if not check("只用隔离空槽", slot == folder.path_join("slot") and not DirAccess.dir_exists_absolute(slot)):
		return false
	var passed := await _replay()
	FileAccess.open(folder.path_join("cost.json"), FileAccess.WRITE).store_line(JSON.stringify(encode(segments), "  "))
	campaign._open_software()
	await process_frame
	await Drain.run(self, campaign)
	return passed
