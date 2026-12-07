extends "res://tools/p4_f/route.gd"

## Hold fire until real projectiles hit twice. Load the resulting production
## CP-03 record at CORE ACCESS and inspect the redrawn six-part model.
func attack_target() -> String:
	if s.mission.integrity>4:
		return ""
	return super.attack_target()


func lit_segments(entity) -> int:
	var lit := 0
	for segment in entity.segments:
		if segment.material_override != entity.palette.graphite:
			lit += 1
	return lit


func play() -> bool:
	if not await super.play():
		return false
	var saved: Dictionary = flow.slot_info()
	var integrity: int = saved.snapshot.missions.R5.integrity
	if not check("实际受损守护终态已持久化",integrity in [1,2,3,4],integrity):
		return false
	key(KEY_ESCAPE)
	if not press_button("加载最近检查点") or not press_button("确认加载"):
		return false
	observe_room()
	var model = s.room._views.R5.functions.R5
	var back := [integrity,model.integrity,lit_segments(model)]
	if not check("CP03 重建时邻房节点亮段等于实际快照",s.card==&"LINK-05" and back==[integrity,integrity,integrity],back):
		return false
	if not await walk(Vector2(0,-29.5)) or not await walk(Vector2(-2,-18.0)):
		return false
	await idle(90)
	model = s.infection_view.functions.R5
	var refused: int = s.combat.spawn_shot("y",Vector3(0,0.45,4),Vector3.BACK,s.logic_seconds,
		2.0,1,-1.0,true,true,"node")
	var active_node := [s.mission.integrity,model.integrity,lit_segments(model)]
	return check("回返已完成 R5 站入供能区，保留亮段，无部署供能或合格威胁生成",
		active_node==back and s.mission.status=="success" and not s.mission.guard_running()
		and not s.mission.supply_active and not s.infection_view._supply.active
		and s.deployment==null and s.combat.shots.is_empty() and refused==0,
		[where(),active_node,refused])
