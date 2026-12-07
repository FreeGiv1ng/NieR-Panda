extends "res://tools/p4_g_r01/route.gd"


func play() -> bool:
	watch_saves()
	var args := OS.get_cmdline_user_args()
	var trial: String = args[3]
	scenario = trial
	var disk: Dictionary = flow.slot_info()
	if not check("独立进程真实文件指纹",disk.ok and disk.fingerprint==args[4] and ui.page=="startup",disk):
		return false
	if not press_button("继续游戏"):
		return false
	observe_room()
	var snap: Dictionary = disk.snapshot
	if not check("直接继续重建真实存档世界与资源",s.card==StringName(snap.room) and s.grid.snapshot()==snap.world
			and s.combat.hp==snap.hp and s.combat.max_hp==snap.max_hp and s.resources.energy==snap.energy and not s.suspended,snap):
		return false
	if scenario=="denied-old":
		return check("拒绝时原来的有效 CP-03 可读",snap.checkpoint=="CP-03" and not s.grid.access_ready("B"),snap)
	if scenario=="reload":
		return check("新版 CP-BOSS 读回、清空战斗并开放北门",snap.checkpoint=="CP-BOSS" and snap.version==2
				and s.grid.access_ready("B") and not flow.closed_gates.ACCESS_EXIT and s.boss==null and s.combat.shots.is_empty()
				and pos()==Vector2(0,1.5),snap)
	if not check("继承真实 v1/v2、五／六容量",snap.checkpoint=="CP-03"
			and snap.version==(1 if scenario=="old-five" else 2) and snap.max_hp==(5 if scenario=="old-five" else 6),snap):
		return false
	if not await enter_r6() or not await R6Driver.fight(self,0) or not await approach_core_access():
		return false
	if not await walk(Vector2.ZERO):
		return false
	for i in 72:
		await tick(Vector2.UP,Vector3.ZERO,false,i==0)
	if not check("未实际发布 CP-BOSS 前不可穿越实体门",s.card==&"ACCESS" and pos().y>-5.5 and flow.slot_info()==disk
			and flow.closed_gates.ACCESS_EXIT,where()):
		return false
	if not await walk(Vector2.ZERO) or not await pulse_at(pos()) or not await save_at("CP-BOSS",trial=="lock-six"):
		return false
	await tick()
	var current: Dictionary = flow.slot_info().snapshot
	return check("CP-BOSS 满资源、开门，旧档权益继承",s.grid.access_ready("B") and not flow.closed_gates.ACCESS_EXIT
			and current.version==2 and current.inherited_timed_guard==(snap.version==1)
			and current.max_hp==snap.max_hp and current.world.spent.has("Capacity")==snap.world.spent.has("Capacity")
			and current.missions.has("R6") and s.grid.infected("B.ROOT"),current)
