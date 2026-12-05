extends SceneTree

const ROOM := preload("res://scenes/visual_tests/p2_b/room.tscn")
const Demo := preload("res://scenes/visual_tests/p2_d/event_demo.gd")
var failures: Array[String] = []
var measurements := {}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)


func run() -> void:
	var room := ROOM.instantiate()
	root.add_child(room)
	var demo := Demo.new()
	room.add_child(demo)
	demo.setup(room)
	demo.select_case(1)
	check(demo.masks.death0.parts.size() == 2 and demo.masks.death1.parts.size() == 1, "both imported model families bound")
	demo.sample(0.45)
	check(demo.enemy_alive == [false, true], "first death settled immediately")
	demo.sample(0.65)
	check(demo.enemy_alive == [false, false] and demo.clouds.size() == 2, "two independent deaths")
	measurements["deaths_650ms"] = demo.stats()
	demo.sample(1.21)
	check(demo.clouds.is_empty(), "dissolve batches released")
	demo.select_case(2)
	demo.sample(Demo.LEAD)
	var player_body: MeshInstance3D = demo.actors.cancelP.get_node("Body")
	var enemy_body: MeshInstance3D = demo.actors.cancelE.get_node("Body")
	var front_x := (player_body.global_transform * player_body.mesh.get_aabb()).end.x
	var facing_x := (enemy_body.global_transform * enemy_body.mesh.get_aabb()).position.x
	check(is_equal_approx(front_x, facing_x) and is_equal_approx(front_x, -2.0), "actual bodies touch at the cancel effect")
	measurements["cancel_contact_x"] = [front_x, facing_x]
	demo.sample(0.46)
	check(demo.clouds.has("cancel") and not demo.actors.cancelP.visible, "cancel removes both rounds")
	demo.sample(1.055)
	check(demo.clouds.has("wall") and not demo.actors.wall.visible, "wall contact fixture")
	demo.sample(1.63)
	check(demo.actors.passP.visible and demo.actors.passE.visible and demo.clouds.is_empty(), "N pass emits nothing")
	demo.select_case(3)
	var walls := room.get_node("Walls")
	var wall_count := walls.get_child_count()
	demo.sample(0.46)
	check(demo.gate_unlocked and demo.clouds.size() == 3, "three gate cells unlocked")
	for gate in demo.gate_originals:
		check(not gate.visible, "gate source removed on unlock")
	for wall in walls.get_children():
		check(wall.visible, "wall visibility retained")
	check(room.get_node("Gates/Cell_0_9").visible, "opposite gate still closed")
	demo.sample(0.78)
	check(demo.clouds.is_empty() and not demo.actors.gate0.visible, "gate residuals clear")
	demo.clear()
	check(room.get_node("Gates/Cell_0_-9").visible and wall_count == walls.get_child_count(), "gate reset")
	demo.select_case(5, 1)
	demo.sample(0.80)
	var before: Vector3 = demo.actors.bracket.position
	demo.sample(0.92)
	check(demo.actors.bracket.position != before and demo.actors.bracket.position == demo.actors.spawn.position, "spawn relocated")
	demo.sample(2.12)
	check(demo.spawn_state == "telegraph" and demo.actors.bracket.visible and demo.masks.spawn.progress > 0.0, "wait for activation")
	demo.sample(2.36)
	check(demo.spawn_state == "active" and not demo.actors.bracket.visible and demo.masks.spawn.progress == 0.0, "delayed activation")
	demo.select_case(5, 2)
	demo.sample(0.90)
	check(not demo.actors.spawn.visible and not demo.actors.bracket.visible and demo.clouds.is_empty(), "cancel clears spawn")
	demo.sample(1.62)
	check(demo.spawn_state == "telegraph" and demo.actors.bracket.visible, "respawn announced")
	demo.cancel_spawn()
	check(demo.spawn_state == "cancelled" and demo.clouds.is_empty(), "external cancel")
	demo.set_spawn_active()
	check(demo.spawn_state == "active" and demo.actors.spawn.visible, "external activation")
	demo.select_case(6)
	demo.sample(0.59)
	var moving: Vector3 = demo.actors.target1.position
	check(demo.clouds.size() == 3, "three transfer pairs")
	demo.sample(0.80)
	check(demo.clouds.size() == 2 and demo.actors.target1.position != moving and not demo.actors.has("target2"), "moving endpoint and removal")
	demo.sample(1.71)
	check(demo.clouds.is_empty() and demo.transfer_drops == 2, "source removal clears links")
	demo.sample(0.61)
	check(demo.clouds.size() == 3 and demo.transfer_drops == 0, "rewind rebuilds fixture")
	demo.select_case(8)
	check(demo.actors.shield.find_child("PyramidFront", true, false) != null, "N04-S white cone loaded")
	demo.sample(0.52)
	measurements["combined_standard_520ms"] = demo.stats()
	check(demo.clouds.size() == 10 and demo.stats().configured_particles == 144, "ten concurrent events")
	demo.sample(demo.duration())
	check(demo.clouds.is_empty(), "all composite streams expire before fixture stops")
	demo.select_case(8, 0, true)
	demo.sample(0.52)
	measurements["combined_basic_520ms"] = demo.stats()
	check(demo.stats().configured_particles == 68, "basic density")
	demo.clear()
	var initial := get_node_count()
	var peak := initial
	for i in 100:
		demo.select_case(2)
		demo.sample(0.46)
		demo.sample(1.06)
		peak = maxi(peak, get_node_count())
		if i % 2 == 0:
			demo.sample(2.26)
		demo.clear()
		check(get_node_count() == initial, "cycle %d released nodes" % i)
	measurements["100_cycles"] = {"start_nodes": initial, "peak_nodes": peak, "end_nodes": get_node_count(),
		"normal_end": 50, "cancel_during_impact": 50}
	room.free()
	print("P2D_EVENTS ", JSON.stringify({"failures": failures, "samples": measurements}))
	quit(0 if failures.is_empty() else 1)
