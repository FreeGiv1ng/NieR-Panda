extends SceneTree

# Schema-only reachability check. No CP-BOSS interaction, Boss scene,
# campaign terminal or victory publisher is installed or invoked.
const Schema := preload("res://scripts/recovery/checkpoint_schema.gd")
const Store := preload("res://scripts/recovery/checkpoint_store.gd")
const World := preload("res://scripts/world/infection_world.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
var results := []
var failures := []


func check(label: String, ok: bool) -> void:
	results.append([label,ok])
	if not ok: failures.append(label)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var saved: Dictionary=Store.new(args[1]).read_slot().snapshot
	check("输入为实际新版 CP-03",saved.get("version")==2 and saved.get("checkpoint")=="CP-03" and Schema.validate(saved))
	if failures.is_empty():
		var snap := saved.duplicate(true)
		snap.world.terminals.erase("R5-S")
		snap.missions.erase("R5-S")
		snap.world.spent.erase("Capacity")
		snap.world.zones["REST.F"].infected=true
		snap.hp=5
		snap.max_hp=5
		snap.inherited_capacity="none"
		check("构造未访支线、五容量 CP-03 候选",Schema.validate(snap))
		var grid := World.new()
		check("重建该候选的世界层",grid.restore(snap.world))
		grid.set_terminal("R6","success")
		grid.mark_checkpoint("CP-BOSS","active")
		var mission := Mission.new("R6",grid)
		mission.reason="goals_completed"
		mission.seal_roster()
		snap.missions.R6=mission.export_state(0.0)
		snap.checkpoint="CP-BOSS"
		snap.room=Schema.POINTS["CP-BOSS"][0]
		snap.spawn=Schema.POINTS["CP-BOSS"][2]
		snap.world=grid.snapshot()
		check("仅验证存档契约：CP-BOSS候选不要求支线",Schema.validate(snap))
		grid.release_root_after_victory()
		snap.world=grid.snapshot()
		snap.completed=true
		snap.kind="completed"
		check("既有根传播净化未访 F，五容量终局候选合法",not grid.infected("REST.F") and not snap.world.spent.has("Capacity") and Schema.validate(snap))
		snap.world.spent.Capacity=true
		snap.hp=6
		snap.max_hp=6
		check("全局净化不等于获得支线奖励",not Schema.validate(snap))
	var out := FileAccess.open(args[0].path_join("results.json"),FileAccess.WRITE)
	out.store_line(JSON.stringify({"steps":0,"checks":results,"failures":failures},"  "))
	out.close()
	quit(int(not failures.is_empty()))
