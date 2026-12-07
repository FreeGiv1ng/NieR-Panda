extends "res://tools/p4_g/route.gd"

const LockStore := preload("res://tools/p3_final/cp03_probe.gd").DirectoryLock


func play() -> bool:
	var args := OS.get_cmdline_user_args()
	seed_slot = flow.slot_info()
	scenario = args[3]
	if not check("独立进程核对确切文件指纹",seed_slot.ok and seed_slot.fingerprint == args[4]
			and ui.page == "startup",seed_slot):
		return false
	if scenario == "completed-reload":
		return check("新进程读取完成档并取消普通继续入口",seed_slot.state == "completed" and seed_slot.snapshot.completed
				and seed_slot.snapshot.hp > 0 and seed_slot.snapshot.max_hp == 5 and not seed_slot.snapshot.world.spent.has("Capacity")
				and seed_slot.snapshot.world.zones.values().all(func(zone): return not zone.infected and zone.remaining.is_empty())
				and ui._body.text.contains("已完成") and ui._buttons.get_child_count() == 1
				and ui._buttons.get_child(0).text == "新游戏",seed_slot)
	if not check("战前文件可继续",seed_slot.state == "checkpoint" and seed_slot.snapshot.checkpoint == "CP-BOSS"):
		return false
	if not press_button("继续游戏"):
		return false
	observe_room()
	if scenario == "unchanged-boss":
		return check("拒绝时保留的原代跨进程真实恢复",s.card == &"ACCESS" and s.combat.hp == 5 and s.combat.max_hp == 5
				and s.grid.snapshot() == seed_slot.snapshot.world and s.grid.infected("B.ROOT") and s.boss == null,where())
	var outcome := []
	flow.resolved.connect(func(kind,gen,at,detail):
		if kind in [&"victory_locked",&"final_root_released",&"completion_recorded"]:
			outcome.append([str(kind),gen,at,detail.duplicate(true)]))
	var media := LockStore.new(slot)
	media.rendezvous = slot.get_base_dir()
	media.armed = true
	flow.store = media
	if not await enter_arena() or not await drive_combat(0):
		return false
	var released := media.release_lock()
	var diag: Dictionary = media.last_write_failure.duplicate(true)
	if not check("真实三阶段结束后同槽发布被拒，胜利、净化和原代文件保留",released and not media.timed_out
			and flow.victory_locked and not flow.completion_saved and s.suspended and not s.resources.active
			and s.combat.shots.is_empty() and s.combat.hp > 0 and not s.grid.infected("B.ROOT")
			and flow.slot_info() == seed_slot and ui.page == "complete" and ui._body.text.contains("战前检查点")
			and diag.get("stage") == "publish_candidate" and diag.godot_error != OK and diag.before == diag.after
			and diag.expected_generation == seed_slot.generation + 1 and diag.cleanup.record_error == OK and diag.cleanup.directory_error != OK
			and outcome.map(func(e): return e[0]) == ["victory_locked","final_root_released"],[where(),diag,outcome]):
		return false
	media.armed = false
	var world: Dictionary = s.grid.snapshot()
	var hp: int = s.combat.hp
	var energy: float = s.resources.energy
	if not press_button("重试写入"):
		return false
	var final: Dictionary = flow.slot_info()
	return check("原窗口只重写完成档，根、生命、资源和容量无重复收益",final.state == "completed" and final.generation == seed_slot.generation + 1
			and final.snapshot.hp == hp and final.snapshot.max_hp == 5 and final.snapshot.energy == energy
			and final.snapshot.world == world and s.grid.snapshot() == world and s.combat.hp == hp and s.resources.energy == energy
			and not world.spent.has("Capacity") and not flow.retry_completion()
			and outcome.map(func(e): return e[0]) == ["victory_locked","final_root_released","completion_recorded"],
			[final,outcome])
