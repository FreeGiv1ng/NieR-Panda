extends "res://tools/p5_wave1/route.gd"

const Practice := preload("res://tools/p5_wave1/practice.gd")
const Drain := preload("res://tools/p5_wave2/audio_drain.gd")


func _capture(label: String) -> void:
	_captures[label] = true
	await process_frame


func play() -> bool:
	if journal:
		journal.close()
		journal = null
	if not check("使用全新隔离试档", slot == folder.path_join("slot") and not DirAccess.dir_exists_absolute(slot)):
		return false
	connect_main()
	var low := OS.get_cmdline_user_args().has("low")
	var passed := await _low_route() if low else await _repeat_boss()
	campaign._open_software()
	await process_frame
	check("返回软件清理房间、临时特效和环境声", not s.active() and campaign.effects._root == null
		and campaign.effects._clouds.is_empty() and not campaign.audio._ambience.playing)
	await Drain.run(self, campaign)
	return passed


func _low_route() -> bool:
	route_name = "shield"
	tactic = "kill"
	if not await campaign_entry() or not await through_data(true) or not await approach_guard(false) \
			or not await fight_waves() or not await cp03_approach(false):
		return false
	var disk: Dictionary = flow.slot_info()
	if not check("跳 CP-02、不使用 H-03、未领取 F，CP-03 修复至 3/5", disk.snapshot.hp == 3
			and disk.snapshot.max_hp == 5 and disk.snapshot.checkpoint == "CP-03"
			and not disk.snapshot.world.spent.has("H-03") and disk.snapshot.world.checkpoints["CP-02"] == "skipped",
			[where(), disk.snapshot.world.spent]):
		return false
	if not await death_retry("CP-03") or not await R6Driver.fight(self, 0) or not await portal():
		return false
	attempt += 1
	if not await encounter(0) or not validate_burst():
		return false
	var end: Dictionary = flow.slot_info()
	return check("三格恢复后七敌防线、战前点满血、三阶段通关", seed_slot.snapshot.hp == 5
		and end.state == "completed" and end.generation == 4 and end.snapshot.max_hp == 5
		and end.snapshot.hp > 0 and not end.snapshot.world.spent.has("Capacity"),
		[where(), end.generation, end.snapshot.hp, end.snapshot.energy])


func _repeat_boss() -> bool:
	if not check("正式六格战前档", Practice.copy_record(slot, "core")):
		return false
	campaign._open_software()
	seed_slot = flow.slot_info()
	_entry("继续游戏").pressed.emit()
	observe_room()
	var measurements := []
	var phases := [1, 2, 3]
	# Each cycle includes a real failure in each of the three phases.
	for cycle in 8:
		for stage: int in phases:
			attempt += 1
			if not await encounter(stage):
				return false
			await idle(8)
			var point := {"attempt":attempt, "phase":stage, "steps":steps,
				"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				"orphans":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
				"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
				"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
				"static_bytes":OS.get_static_memory_usage(), "effects":campaign.effects._clouds.size()}
			measurements.append(point)
			if not check("重试后无孤儿节点、残留特效或跨代写入", point.orphans == 0
					and point.effects == 0 and flow.slot_info() == seed_slot, point):
				return false
			print("P6 retry ", point)
	var out := FileAccess.open(folder.path_join("cycles.json"), FileAccess.WRITE)
	out.store_line(JSON.stringify(measurements, "  "))
	out.close()
	attempt += 1
	if not await encounter(0):
		return false
	var rays := []
	for burst: Dictionary in scan_cycles.values():
		var heading: Vector3 = burst.lock.direction
		var shot: Vector3 = burst.rounds[0].shots[0][4]
		rays.append({"lock":encode(heading), "flight":encode(shot), "exact":shot == heading,
			"normalized_exact":shot == heading.normalized(), "distance":heading.distance_to(shot)})
	FileAccess.open(folder.path_join("directions.json"), FileAccess.WRITE).store_line(JSON.stringify(rays, "  ", true, true))
	return validate_burst() and check("连续三阶段反复失败后仍只完成一次",
		flow.completion_saved and flow.slot_info().generation == seed_slot.generation + 1
		and flow.slot_info().state == "completed" and recoveries.size() == 24, where())
