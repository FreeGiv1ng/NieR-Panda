extends SceneTree

const RoomSpec := preload("res://scripts/world/room_spec.gd")
const WorldRoom := preload("res://scripts/world/world_room.gd")
const BlockScene := preload("res://assets/models/visual_tests/p2_a/cube.glb")
const FloorShader := preload("res://scenes/visual_tests/p2_b/materials/floor.gdshader")
const GateShader := preload("res://scenes/visual_tests/p2_b/materials/gate.gdshader")
const SIZES := [Vector2i(15, 13), Vector2i(21, 17), Vector2i(25, 21), Vector2i(29, 25)]
# Independent expected values from LEVEL_DESIGN. Connections are actual walks.
const CARDS := [
	["T1", 0, false, true, Vector3(0, 0, 4)], ["T2", 0, true, true, Vector3(0, 0, 4)],
	["R1", 1, false, true, Vector3(-1, 0, 6)], ["R2", 1, true, true, Vector3(-1, 0, 6)],
	["R3", 2, true, true, Vector3(0, 0, 8)], ["R4", 1, false, true, Vector3(-1, 0, 6)],
	["R5", 1, true, true, Vector3(-2, 0, 6)], ["R6", 2, true, false, Vector3(0, 0, 8)],
	["B", 3, true, false, Vector3(0, 0, 10)],
]

var failures: Array[String] = []
var assertions := 0
var card: String


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(card + " / " + label)


func run() -> void:
	var rows := []
	var source := BlockScene.instantiate()
	var unit_mesh: Mesh = source.find_child("Cube_Bevel", true, false).mesh
	source.free()
	for row: Array in CARDS:
		card = row[0]
		var spec := RoomSpec.new()
		spec.card = card
		var room := WorldRoom.create(spec)
		check(room != null, "room created")
		if room == null:
			continue
		root.add_child(room)
		var size: Vector2i = SIZES[row[1]]
		var floor_node: MeshInstance3D = room.get_node("Floor")
		check(floor_node.transform.is_equal_approx(Transform3D.IDENTITY), "floor centered on XZ plane")
		check(floor_node.mesh.size == Vector2(size), "floor spans design boundaries")
		check(floor_node.material_override.shader == FloorShader, "P2 floor shader")

		check_ring(room, size, row[2], row[3], unit_mesh)
		var camera: Camera3D = room.get_node("Camera3D")
		var expected := Vector3(0, 33.378619, 15.385837) * (size.y + 4.0) / 21.0
		check(camera.position.is_equal_approx(expected), "camera scale")
		check(camera.rotation_degrees.is_equal_approx(Vector3(-68, 0, 0)), "68-degree +Z camera")
		check(camera.projection == Camera3D.PROJECTION_PERSPECTIVE and camera.current
			and camera.keep_aspect == Camera3D.KEEP_HEIGHT and is_equal_approx(camera.fov, 34.5),
			"perspective vertical FOV")
		var light: DirectionalLight3D = room.get_node("Key")
		check(light.shadow_enabled and is_equal_approx(light.light_energy, 0.62)
			and is_equal_approx(light.shadow_opacity, 0.77), "key light and shadows")
		var environment: Environment = room.get_node("Studio").environment
		check(environment.ssao_enabled and is_equal_approx(environment.ambient_light_energy, 0.57),
			"studio environment")
		var cleaner: Node3D = room.get_node("Cleaner")
		check(cleaner.scene_file_path == "res://assets/models/p2_c/cleaner.tscn"
			and cleaner.get_node("Model").scene_file_path == "res://assets/models/p2_c/cleaner.glb",
			"native CLEANER assembly")
		check(cleaner.transform.is_equal_approx(Transform3D(Basis.IDENTITY, row[4])), "ground root and reference start")
		check(cleaner.get_node("Center").position.is_equal_approx(Vector3(0, 0.12, 0))
			and cleaner.get_node("Forward").position.is_equal_approx(Vector3(0, 0.12, -0.49))
			and cleaner.get_node("Muzzle").position.is_equal_approx(Vector3(0, 0.12, -0.505)),
			"original -Z markers")
		check(not room.has_node("Diagnostics") and not room.has_method("set_gates_open"), "viewer isolation")
		rows.append({"card": card, "clear_xz": [size.x, size.y],
			"camera_xyz": [camera.position.x, camera.position.y, camera.position.z],
			"entry": row[2], "exit": row[3], "wall_cells": room.get_node("Walls").get_child_count(),
			"gate_cells": room.get_node("Gates").get_child_count()})
		room.free()

	var result := {"engine": Engine.get_version_info().string, "rooms": rows,
		"assertions": assertions, "failures": failures}
	var args := OS.get_cmdline_user_args()
	if args.size() == 1:
		var report := FileAccess.open(args[0], FileAccess.WRITE)
		if report == null:
			push_error("Cannot open world report")
			quit(1)
			return
		report.store_string(JSON.stringify(result, "  ") + "\n")
	print("P3A_WORLD ", JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)


func check_ring(room: Node3D, size: Vector2i, entry: bool, exit_side: bool, mesh: Mesh) -> void:
	var walls := room.get_node("Walls")
	var gates := room.get_node("Gates")
	var edge := (size + Vector2i.ONE) / 2
	var expected_gates := 3 * (int(entry) + int(exit_side))
	check(gates.get_child_count() == expected_gates, "three unit slots per connected end")
	check(walls.get_child_count() + gates.get_child_count() == 2 * (size.x + size.y) + 4, "complete ring")
	for z in range(-edge.y, edge.y + 1):
		for x in range(-edge.x, edge.x + 1):
			if absi(x) != edge.x and absi(z) != edge.y:
				continue
			var gate := absi(x) <= 1 and ((z == edge.y and entry) or (z == -edge.y and exit_side))
			var cell := "Cell_%d_%d" % [x, z]
			var block := (gates if gate else walls).get_node_or_null(cell) as MeshInstance3D
			check(block != null, cell + " connection placement")
			if block == null:
				continue
			check(block.global_transform.is_equal_approx(Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
				and block.mesh == mesh and block.mesh.get_aabb().size.is_equal_approx(Vector3.ONE),
				cell + " inherited unit block")
			if gate:
				check(block.material_override.shader == GateShader, cell + " red stripe shader")
			else:
				var material := block.material_override as StandardMaterial3D
				check(material != null and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
					and material.albedo_color == Color("#edece7"), cell + " opaque white wall")
	for side: int in [1, -1]:
		var label := "EntryThreshold" if side == 1 else "ExitThreshold"
		var connected := entry if side == 1 else exit_side
		var threshold := room.get_node_or_null("Surround/" + label) as MeshInstance3D
		check((threshold != null) == connected, label + " actual connection only")
		if threshold != null:
			check(threshold.position == Vector3(0, 0, side * (size.y / 2.0 + 1.0))
				and threshold.mesh.size == Vector2(3, 2), label + " three-unit width")
