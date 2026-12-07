extends "res://tools/p4_h/route.gd"


func play() -> bool:
	var args := OS.get_cmdline_user_args()
	var maximum := int(args[3])
	var saved: Dictionary = flow.slot_info()
	if not check("独立进程实读完成档，普通继续入口关闭",saved.ok and saved.state=="completed"
			and saved.fingerprint==args[4] and saved.snapshot.completed and saved.snapshot.max_hp==maximum
			and ui.page=="startup" and ui._buttons.get_child_count()==1
			and ui._buttons.get_child(0).text=="新游戏" and s.suspended,saved):
		return false
	if not check("真实二进制保留 F 权益及每区净化",saved.snapshot.world.spent.has("Capacity")== (maximum==6)
			and saved.snapshot.world.zones.values().all(func(zone):return not zone.infected and zone.remaining.is_empty()),saved.snapshot.world):
		return false
	if not press_button("新游戏"):
		return false
	if not check("覆写确认前保留原记录",ui.page=="new_confirm" and flow.slot_info()==saved,where()):
		return false
	key(KEY_ESCAPE)
	if not check("离开确认后仍显示本局完成",ui.page=="startup" and flow.slot_info()==saved,where()):
		return false
	if not press_button("新游戏") or not press_button("从 T1 开始"):
		return false
	observe_room()
	return check("确认新局才清除旧完成档，生命和感染重新开始",
		flow.slot_info().state=="empty" and s.card==&"T1" and s.combat.hp==5 and s.combat.max_hp==5
		and s.resources.energy==100 and s.grid.infected("B.ROOT") and s.grid.function_state("Capacity")=="locked"
		and ui.page.is_empty() and not flow.victory_locked and not s.suspended,where())
