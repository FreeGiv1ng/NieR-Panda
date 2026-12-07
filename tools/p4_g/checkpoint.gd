extends "res://tools/p4_f_r01/storage.gd"

# This driver only injects a Windows handle that denies publication. Combat,
# movement, portal, confirmation, and continue all use the campaign entry.
func play() -> bool:
	var args := OS.get_cmdline_user_args()
	var disk: Dictionary = flow.slot_info()
	scenario = args[3]
	if not check("原始二进制指纹及启动窗口",disk.ok and disk.fingerprint == args[4] and ui.page == "startup",disk):
		return false
	if not press_button("继续游戏"):
		return false
	observe_room()
	var snap: Dictionary = disk.snapshot
	if not check("新进程从磁盘重建生命、权益及完整世界",s.card == StringName(snap.room)
			and s.combat.hp == snap.hp and s.combat.max_hp == snap.max_hp and s.grid.snapshot() == snap.world
			and s.resources.energy == snap.energy and not s.suspended,[where(),snap]):
		return false
	if scenario == "denied-old":
		return check("被拒时上一代仍可继续",snap.checkpoint == "CP-03" and not s.grid.access_ready("B"),snap)
	if scenario == "reload":
		return check("战前档恢复 CORE ACCESS、门禁、初始感染与零附属",snap.checkpoint == "CP-BOSS"
				and pos() == Vector2(0,1.5) and s.combat.shots.is_empty() and s.combat.targets.is_empty()
				and s.grid.infected("B.ROOT") and s.grid.access_ready("B") and not flow.closed_gates.ACCESS_EXIT
				and flow.can_checkpoint().is_empty() and s.boss == null and s.mission.status == "active",where())
	if not check("前序检查点及历史编制",snap.checkpoint == "CP-03" and snap.version == (1 if scenario == "old-five" else 2)
			and snap.max_hp == (5 if scenario == "old-five" else 6) and not s.grid.access_ready("B"),snap):
		return false
	if not await enter_r6() or not await R6Driver.fight(self,0) or not await portal():
		return false
	scenario = args[3]
	# Verify the closed gate by actually walking into it before opening a modal.
	if not await walk(Vector2(0,0)):
		return false
	for i in 72:
		await tick(Vector2.UP,Vector3.ZERO,false,i == 0)
	if not check("未存档的闪避与持续前行受实体门阻挡",s.card == &"ACCESS" and pos().y > -5.5
			and flow.closed_gates.ACCESS_EXIT and flow.slot_info() == disk,where()):
		return false
	if not await walk(Vector2.ZERO) or not await pulse_at(pos()):
		return false
	flow.resolved.connect(func(kind,_gen,_at,detail):
		if kind == &"checkpoint_committed": checkpoint_receipts.append(detail.duplicate(true)))
	key(KEY_E)
	if not check("真实必选确认窗口、无跳过按钮",ui.page == "checkpoint" and flow._decision == "CP-BOSS"
			and not flow.skip() and flow._valid_choice() and str(s.combat.max_hp) in ui._body.text,ui._body.text):
		return false
	key(KEY_ESCAPE)
	if not check("取消不占用资格及资源",flow.slot_info() == disk and flow.can_checkpoint() == "CP-BOSS"
			and not s.grid.access_ready("B") and s.resources.energy < 100,where()):
		return false
	key(KEY_E)
	var before := transaction_state()
	if scenario == "lock-six":
		var media := LockStore.new(slot)
		media.rendezvous = slot.get_base_dir()
		media.armed = true
		flow.store = media
		if not press_button("修复并记录"):
			return false
		var released := media.release_lock()
		var denied: Dictionary = media.last_write_failure.duplicate(true)
		if not check("Windows 真实拒绝最终目录发布，旧档和全部当局状态保留",released and not media.timed_out
				and before == transaction_state() and denied.get("stage") == "publish_candidate" and denied.godot_error != OK
				and denied.before == denied.after and denied.before.fingerprint == disk.fingerprint
				and denied.expected_generation == disk.generation + 1 and denied.source_exists and not denied.target_exists
				and denied.cleanup.record_error == OK and denied.cleanup.directory_error != OK
				and denied.cleanup.source_remains,[before,denied]):
			return false
		media.armed = false
	if not press_button("修复并记录"):
		return false
	await tick()
	var after := transaction_state()
	var committed: Dictionary = after.slot.snapshot
	return check("原窗口合法发布一次，CP-BOSS 满容量能量并开门",committed.version == 2 and committed.checkpoint == "CP-BOSS"
			and committed.max_hp == snap.max_hp and committed.hp == snap.max_hp and committed.energy == 100
			and after.life == [snap.max_hp,snap.max_hp] and after.energy == 100 and not flow.closed_gates.ACCESS_EXIT
			and s.grid.access_ready("B") and committed.inherited_timed_guard == (snap.version == 1)
			and committed.inherited_capacity == ("cleansed" if snap.version == 1 and not s.grid.infected("REST.F") else "none")
			and committed.missions.has("R6") and s.grid.infected("B.ROOT")
			and after.commits == before.commits + 1 and after.resets == before.resets + 1
			and after.modal == "" and after.page == "" and flow.can_checkpoint() == "",after)
