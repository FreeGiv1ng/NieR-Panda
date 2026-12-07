extends "res://tools/p4_g/route.gd"

const LockStore := preload("res://tools/p3_final/cp03_probe.gd").DirectoryLock
var save_receipts := []
var skip_receipts := []
var write_failure_at := ""
var abandon_failed_write := false


func watch_saves() -> void:
	flow.resolved.connect(func(kind, _gen, at, detail):
		if kind == &"checkpoint_committed":
			save_receipts.append(detail.id)
		elif kind == &"checkpoint_skipped":
			skip_receipts.append([detail.id, str(s.card), flow.phase, at]))


func state_before_save() -> Array:
	return [flow.slot_info(), s.grid.snapshot(), s.combat.hp, s.combat.max_hp, s.resources.energy,
		s.logic_seconds, flow.closed_gates.duplicate(), save_receipts.size(), abilities.get("checkpoint_reset",0)]


func hold_e() -> void:
	var echo := InputEventKey.new()
	echo.keycode = KEY_E
	echo.physical_keycode = KEY_E
	echo.pressed = true
	echo.echo = true
	note("echo", "E")
	root.push_input(echo,true)


func save_at(id: String, reject_write := false, abandon := false) -> bool:
	if not check(id+" 在合法交互范围",flow.can_checkpoint()==id and ui.page.is_empty(),where()):
		return false
	var before := state_before_save()
	hold_e()
	if not check(id+" 长按回声不发起事务",before==state_before_save(),where()):
		return false
	if reject_write:
		var media := LockStore.new(slot)
		media.rendezvous = slot.get_base_dir()
		media.armed = true
		flow.store = media
		key(KEY_E)
		var released := media.release_lock()
		var denied: Dictionary = media.last_write_failure
		note("write_denied",denied)
		if not check(id+" 实际拒绝发布保全旧档、门禁和当局",
				released and not media.timed_out and before==state_before_save()
				and denied.get("stage")=="publish_candidate" and denied.godot_error!=OK
				and denied.before==denied.after and denied.before.fingerprint==before[0].fingerprint
				and denied.cleanup.record_error==OK and not denied.target_exists
				and ui.page.is_empty() and flow.modal.is_empty() and not s.suspended
				and "记录失败" in ui._checkpoint_notice and flow.can_checkpoint()==id,[where(),denied]):
			return false
		media.armed = false
		if abandon:
			return true
	key(KEY_E)
	var record: Dictionary = flow.slot_info()
	var expected: int = mini(before[2]+2,before[3]) if id in ["CP-02","CP-03"] else before[3]
	if not check(id+" 一次按 E 发布并实际修复",
			record.state=="checkpoint" and record.snapshot.checkpoint==id
			and record.generation==before[0].generation+1 and record.snapshot.hp==expected
			and s.combat.hp==expected and s.resources.energy==100 and s.logic_seconds==before[5]
			and save_receipts.size()==before[7]+1 and abilities.get("checkpoint_reset",0)==before[8]+1
			and ui.page.is_empty() and flow.modal.is_empty() and not s.suspended
			and "已记录" in ui._checkpoint_notice and flow.can_checkpoint().is_empty(),[where(),record]):
		return false
	var after := state_before_save()
	hold_e()
	key(KEY_E)
	return check(id+" 已记录后再次按 E 不重复收益",state_before_save()==after,where())


func checkpoint() -> bool:
	scenario = "STORY / CP-01"
	key(KEY_E)
	await tick()
	if not check("通信异常后接管",s.grid.story_complete(),where()):
		return false
	if not await walk(Vector2(0,-35)):
		return false
	key(KEY_E)
	if not check("未记录 CP-01 时 P-01 拒绝传输",flow.phase=="passage" and flow.slot_info().state=="empty" and not s.grid.access_ready("P-01"),where()):
		return false
	if not await walk(Vector2(0,-32)) or not await save_at("CP-01"):
		return false
	return check("CP-01 放行 P-01",s.grid.access_ready("P-01"),where())


func choice(id: String, skip_it: bool) -> bool:
	if id==write_failure_at:
		return await save_at(id,true,abandon_failed_write)
	if skip_it:
		return check(id+" 路过保留待记录和当前存档",flow.can_checkpoint()==id and s.grid.function_state(id)=="ready" and ui.page.is_empty(),where())
	return await save_at(id)


func p02() -> bool:
	scenario = "P-02"
	# This point lies in the overlap of both interaction ranges.
	if not await walk(Vector2(0,-70.2)):
		return false
	var before: Dictionary = flow.slot_info()
	var world: Dictionary = s.grid.snapshot()
	var life := [s.combat.hp,s.combat.max_hp]
	var balance: float = s.resources.energy
	var skip: bool = s.grid.function_state("CP-02")=="ready"
	var previous_room: WeakRef = weakref(s.room)
	var account = s.resources
	var count := skip_receipts.size()
	key(KEY_E)
	if not check("P-02 在重叠处按最近设施抽离，尚未跳过 CP-02",
			flow.phase=="extract" and s.suspended and s.grid.snapshot()==world and skip_receipts.size()==count,where()):
		return false
	for i in 100:
		if flow.phase=="reconstruct":
			break
		await tick()
	if skip:
		world.checkpoints["CP-02"]="skipped"
	if not check("P-02 真实提交后才登记跳过，旧槽及资源保留",
			s.card==&"R4" and flow.phase=="reconstruct" and s.suspended and previous_room.get_ref()==null
			and not account.active and flow.slot_info()==before and s.grid.snapshot()==world
			and life==[s.combat.hp,s.combat.max_hp] and balance==s.resources.energy
			and skip_receipts.size()==count+int(skip),[where(),skip_receipts]):
		return false
	for i in 100:
		if flow.phase=="battle":
			break
		await tick()
	return verify_r4_entry()


func cp03_approach(skip_it: bool) -> bool:
	scenario = "LINK-05 / R6"
	var terminal: float = s.mission.terminal_at
	var integrity: int = s.mission.integrity
	var previous: Dictionary = flow.slot_info()
	if not await walk(Vector2(-2,-28.5)) or not await walk(Vector2(0,-35.4)):
		return false
	if not check("进入 R6 准备区后 CP-03 仍 ready，可返回",
			s.card==&"R6" and flow.phase=="prepare" and s.deployment==null and s.grid.function_state("CP-03")=="ready"
			and not flow.closed_gates.R6_ENTRY and flow.slot_info()==previous,where()):
		return false
	if not await walk(Vector2(0,-29.5)):
		return false
	if not check("回返守护保持实际绝对终态",s.card==&"R5" and s.mission.status=="success"
			and s.mission.terminal_at==terminal and s.mission.integrity==integrity and not s.mission.supply_active and live_count()==0,where()):
		return false
	if not await walk(Vector2(0,-32)) or not await choice("CP-03",skip_it):
		return false
	if not skip_it:
		var saved: Dictionary = flow.slot_info().snapshot.missions.R5
		if not check("CP-03 保留真实三波守护终态",saved.reason=="guard_waves_completed"
				and saved.terminal_at==terminal and saved.integrity==integrity,saved):
			return false
	var count := skip_receipts.size()
	if not await enter_r6():
		return false
	return check("R6 正式开战封返才登记未记录的 CP-03",
			s.grid.function_state("CP-03")==("skipped" if skip_it else "active")
			and skip_receipts.size()==count+int(skip_it)
			and (not skip_it or (flow.slot_info()==previous and skip_receipts.back().slice(0,3)==["CP-03","R6","battle"])),
			[where(),skip_receipts])


func portal() -> bool:
	if not await approach_core_access():
		return false
	scenario = "CP-BOSS"
	if not await walk(Vector2.ZERO):
		return false
	var before: Dictionary = flow.slot_info()
	if not check("CP-BOSS 发布前实体门保持关闭",flow.closed_gates.ACCESS_EXIT and not s.grid.access_ready("B"),where()):
		return false
	if not await save_at("CP-BOSS",write_failure_at=="CP-BOSS"):
		return false
	await tick()
	return check("真实 CP-BOSS 发布后开门",flow.slot_info().generation==before.generation+1
		and s.grid.access_ready("B") and not flow.closed_gates.ACCESS_EXIT,where()) and save_record()


func play() -> bool:
	watch_saves()
	if mode in ["skip_both","skip_third"]:
		return await campaign_to_boundary()
	return await super.play()
