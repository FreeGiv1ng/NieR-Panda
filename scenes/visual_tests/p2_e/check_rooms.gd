extends SceneTree

# Independent expectations from DEC-069 and DEC-105. Run on the actual gallery.
const SCENE_PATH := "res://scenes/visual_tests/p2_e/inspection.tscn"
const NAMES := ["S", "M", "L", "XL"]
const SIZES := [Vector2i(15, 13), Vector2i(21, 17), Vector2i(25, 21), Vector2i(29, 25)]
const BASE_ROOM := preload("res://scenes/visual_tests/p2_b/room.tscn")
const DESIGN := Rect2(0, 0, 1920, 1080)
var failures: Array[String] = []
var samples := {}
var phase := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(phase + " / " + label)


func run() -> void:
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		quit(1)
		return
	var gallery = packed.instantiate()
	root.add_child(gallery)
	var base = BASE_ROOM.instantiate()
	root.add_child(base)
	var stage: SubViewport = gallery.get_node("Stage")
	check(stage.size == Vector2i(1920, 1080) and stage.msaa_3d == Viewport.MSAA_4X, "stage / MSAA")
	phase = "entry controls"
	check(gallery.room_index == 1 and gallery.layout_index == 0, "default M overview")
	gallery._set_focus(true)
	for key in [KEY_1, KEY_2, KEY_3, KEY_4]:
		send_key(gallery, key)
		check(gallery.room_index == key - KEY_1, "1-4 select a room")
	send_key(gallery, KEY_TAB)
	check(gallery.layout_index == 1, "near-wall layout")
	for expected_gap in [0.55, 0.70, 0.43]:
		send_key(gallery, KEY_I)
		var cleaner: Node3D = gallery.exhibits.actors[0]
		check(is_equal_approx(12.5 - cleaner.position.z, expected_gap), "CLEANER wall clearance")
	for turn in 8:
		send_key(gallery, KEY_R)
		check(gallery.yaw_step == (turn + 1) % 8, "45-degree yaw stepping")
	send_key(gallery, KEY_V)
	check(not gallery.exhibits.visible, "empty control")
	send_key(gallery, KEY_V)
	send_key(gallery, KEY_RIGHT)
	check(gallery.layout_index == 2 and gallery.region_offset == 1, "region stepping")
	send_key(gallery, KEY_A)
	check(gallery.reference, "60-degree reference")
	send_key(gallery, KEY_A)
	check(not gallery.reference, "return to current angle")
	for key in [KEY_1, KEY_2, KEY_3, KEY_4]:
		send_key(gallery, KEY_A)
		send_key(gallery, key)
		var selected_camera: Camera3D = stage.get_camera_3d()
		check(not gallery.reference and is_equal_approx(selected_camera.rotation_degrees.x, -68.0),
			"room selection restores baseline angle")
	send_key(gallery, KEY_LEFT)
	send_key(gallery, KEY_TAB)
	var initial_counts := {}
	for cycle in 2:
		for index in SIZES.size():
			phase = NAMES[index]
			gallery.select_room(index)
			gallery.select_layout(0)
			await process_frame
			await process_frame
			var room = gallery.get_node("Stage/Room")
			var camera: Camera3D = room.get_node("Camera3D")
			var node_count := gallery.find_children("*", "", true, false).size()
			if cycle > 0:
				check(initial_counts[phase] == node_count, "node count after repeated switch")
				continue
			initial_counts[phase] = node_count
			var size: Vector2i = SIZES[index]
			var record := geometry(room, base, size)
			check(stage.get_camera_3d() == camera and stage.find_children("*", "Camera3D", true, false).size() == 1,
				"single camera belongs to current room")
			record.camera = projection(camera, size, 68.0)
			if index == 1:
				check(camera.transform.is_equal_approx(base.get_node("Camera3D").transform), "M camera transform")
			record.entities = measure_actors(gallery.get_node("Stage/Exhibits"), camera)
			record.region_placements = check_layouts(gallery, size)
			if index >= 2:
				record.motion = check_motion(gallery)
			record.gallery_nodes = node_count
			var transform_before := camera.transform
			gallery.select_room(index, true)
			await process_frame
			camera = gallery.get_node("Stage/Room/Camera3D")
			record.reference_camera = projection(camera, size, 60.0)
			gallery.select_room(index)
			await process_frame
			camera = gallery.get_node("Stage/Room/Camera3D")
			check(camera.transform.is_equal_approx(transform_before), "restored 68-degree camera")
			samples[phase] = record
	base.free()
	gallery.free()
	var result := {"engine": Engine.get_version_info().string, "display": DisplayServer.get_name(),
		"method": "Runtime scene inspection and projection at 1920x1080. Entity bounds use projected mesh vertices before occlusion, excluding projectile Halo and Trail.",
		"switch_cycles": 2, "rooms": samples, "failures": failures}
	var args := OS.get_cmdline_user_args()
	if args.size() == 1:
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if file == null:
			push_error("Cannot write specified JSON")
			quit(1)
			return
		file.store_string(JSON.stringify(result, "  ") + "\n")
	print("P2E_ROOMS ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)


func send_key(gallery: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	gallery._input(event)


func geometry(room: Node3D, base: Node3D, size: Vector2i) -> Dictionary:
	var floor_mesh: MeshInstance3D = room.get_node("Floor")
	var field := floor_mesh.mesh as PlaneMesh
	check(field != null and field.size.is_equal_approx(Vector2(size)), "floor dimensions")
	check(floor_mesh.global_transform.is_equal_approx(Transform3D.IDENTITY), "centered XZ floor")
	check(floor_mesh.material_override == base.get_node("Floor").material_override, "P2-B floor shader/material")
	check(room.get_node("Studio").environment == base.get_node("Studio").environment, "P2-B environment")
	var key: DirectionalLight3D = room.get_node("Key")
	var original: DirectionalLight3D = base.get_node("Key")
	check(key.transform.is_equal_approx(original.transform) and key.light_energy == original.light_energy
		and key.shadow_enabled and key.shadow_opacity == original.shadow_opacity
		and key.light_color == original.light_color, "P2-B light")
	var radius := (size + Vector2i.ONE) / 2
	var occupied := {}
	var walls := room.get_node("Walls")
	var gates := room.get_node("Gates")
	check(walls.is_visible_in_tree() and gates.is_visible_in_tree(), "wall and gate containers")
	var reference: MeshInstance3D = base.get_node("Walls").get_child(0)
	var gate_ref: MeshInstance3D = base.get_node("Gates").get_child(0)
	for group: Node in [walls, gates]:
		for block: MeshInstance3D in group.get_children():
			var p := block.global_position
			var cell := Vector2i(roundi(p.x), roundi(p.z))
			var at_end := absi(cell.y) == radius.y
			check(p.is_equal_approx(Vector3(cell.x, 0, cell.y)) and block.global_basis.is_equal_approx(Basis.IDENTITY),
				"grid placement " + str(cell))
			check(not occupied.has(cell) and absi(cell.x) <= radius.x and absi(cell.y) <= radius.y
				and (absi(cell.x) == radius.x or at_end), "perimeter location " + str(cell))
			occupied[cell] = true
			check(block.is_visible_in_tree() and block.mesh == reference.mesh and
				block.mesh.get_aabb().size.is_equal_approx(Vector3.ONE), "visible unit block " + str(cell))
			check((at_end and absi(cell.x) <= 1) == (group == gates), "gate slot " + str(cell))
			if group == gates:
				check(block.material_override.shader == gate_ref.material_override.shader, "gate stripes")
			else:
				var wall := block.material_override as StandardMaterial3D
				var ref := reference.material_override as StandardMaterial3D
				check(wall != null and wall.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
					and wall.albedo_color == ref.albedo_color and wall.roughness == ref.roughness
					and wall.metallic_specular == ref.metallic_specular, "opaque P2-B wall")
	check(occupied.size() == 2 * (size.x + size.y) + 4 and gates.get_child_count() == 6, "complete ring")
	for side: String in ["EntryThreshold", "ExitThreshold"]:
		var threshold: MeshInstance3D = room.get_node("Surround/" + side)
		var sign_z := 1 if side == "EntryThreshold" else -1
		check(threshold.mesh.size.is_equal_approx(Vector2(3, 2)) and threshold.global_position.is_equal_approx(
			Vector3(0, 0, sign_z * (size.y / 2.0 + 1.0))), "apron width, depth and position")
	return {"clear_xz": [size.x, size.y], "cells": size.x * size.y, "walls": walls.get_child_count(),
		"gates": gates.get_child_count(), "occupied_perimeter_cells": occupied.size()}


func projection(camera: Camera3D, size: Vector2i, degrees: float) -> Dictionary:
	check(camera.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(camera.fov, 34.5)
		and camera.rotation_degrees.is_equal_approx(Vector3(-degrees, 0, 0)), "fixed +Z perspective/FOV")
	var far_y := INF
	var near_y := -INF
	# Every extremal corner of the opaque ring including its top, and both aprons.
	for x in [-1, 1]:
		for z in [-1, 1]:
			for y in [0, 1]:
				var world := Vector3(x * (size.x / 2.0 + 1), y, z * (size.y / 2.0 + 1))
				var pixel := camera.unproject_position(world)
				check(camera.is_position_in_frustum(world) and DESIGN.has_point(pixel), "wall envelope on screen")
				far_y = minf(far_y, pixel.y)
				near_y = maxf(near_y, pixel.y)
			var apron := Vector3(x * 1.5, 0, z * (size.y / 2.0 + 2))
			var point := camera.unproject_position(apron)
			check(camera.is_position_in_frustum(apron) and DESIGN.has_point(point), "threshold on screen")
			far_y = minf(far_y, point.y)
			near_y = maxf(near_y, point.y)
	check(near_y < 1006, "geometry above bottom HUD")
	var distance := camera.position.y / camera.basis.z.y
	var target := camera.position - camera.basis.z * distance
	return {"angle_deg": -camera.rotation_degrees.x, "vertical_fov_deg": camera.fov,
		"target_z": target.z, "distance": distance, "ring_and_apron_top_y_px": far_y,
		"ring_and_apron_bottom_y_px": near_y}


func measure_actors(exhibits: Node3D, camera: Camera3D) -> Dictionary:
	var actors := {}
	for actor: Node3D in exhibits.get("actors"):
		var bounds := Rect2()
		var count := 0
		var parts := actor.find_children("*", "MeshInstance3D", true, false)
		for part: MeshInstance3D in parts:
			if part.name in [&"Halo", &"Trail"]:
				continue
			for surface in part.mesh.get_surface_count():
				var points: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for vertex in points:
					var xy := camera.unproject_position(part.to_global(vertex))
					bounds = Rect2(xy, Vector2.ZERO) if count == 0 else bounds.expand(xy)
					count += 1
		var asset := actor.scene_file_path
		check(actor.is_visible_in_tree() and actor.global_basis.get_scale().is_equal_approx(Vector3.ONE)
			and bounds.has_area() and DESIGN.encloses(bounds), "visible native-scale entity " + asset)
		check(not actors.has(asset), "duplicate asset " + asset)
		actors[asset] = {"world_xyz": [actor.position.x, actor.position.y, actor.position.z],
			"body_projection_wh_px": [bounds.size.x, bounds.size.y]}
	check(actors.size() == 7, "seven overview assets")
	for asset: String in ["models/p2_c/cleaner", "models/p2_c/cylinder", "models/p2_c/sphere",
		"projectiles/p2_c/player", "projectiles/p2_c/y", "projectiles/p2_c/n"]:
		check(actors.has("res://assets/" + asset + ".tscn"), asset + " wrapper")
	check(actors.has("res://assets/models/p2_c/block_black.tscn")
		or actors.has("res://assets/models/p2_c/block_shield.tscn"), "block family wrapper")
	return actors


func check_layouts(gallery: Node, size: Vector2i) -> int:
	var actors: Array = gallery.get_node("Stage/Exhibits").get("actors")
	var covered := {}
	for actor: Node3D in actors:
		covered[actor.name] = {}
	gallery.select_layout(1)
	for actor: Node3D in actors:
		var distance := size.y * 0.5 - actor.global_position.z
		check(distance > 0 and distance <= 0.63, "near-wall row " + str(actor.name))
	for offset in 9:
		gallery.region_offset = offset
		gallery.select_layout(2)
		for actor: Node3D in actors:
			var point := actor.global_position
			var near_x := size.x * 0.5 - absf(point.x) < 0.64
			var near_z := size.y * 0.5 - absf(point.z) < 0.64
			var category := Vector2i(signi(roundi(point.x)) if near_x else 0, signi(roundi(point.z)) if near_z else 0)
			check(absf(point.x) < size.x * 0.5 and absf(point.z) < size.y * 0.5, "root on floor")
			if category == Vector2i.ZERO:
				check(is_zero_approx(point.x) and is_zero_approx(point.z), "central sample")
			covered[actor.name][category] = true
	var total := 0
	for name in covered:
		check(covered[name].size() == 9, "nine unique center/edge/corner positions for " + str(name))
		total += covered[name].size()
	gallery.region_offset = 0
	gallery.select_layout(0)
	return total


func check_motion(gallery: Node) -> Dictionary:
	gallery.select_layout(2)
	send_key(gallery, KEY_TAB)
	check(gallery.layout_index == 3 and gallery.motion_playing, "enter moving sample")
	var shots: Array = gallery.exhibits.actors.slice(4)
	var start: Array[Vector3] = []
	for shot: Node3D in shots:
		start.append(shot.position)
	send_key(gallery, KEY_SPACE)
	gallery._process(0.1)
	check(shots[0].position.is_equal_approx(start[0]), "pause motion")
	send_key(gallery, KEY_SPACE)
	var samples_at_half_leg := []
	for quarter in 4:
		gallery._process(0.4)
		var positions := []
		for index in shots.size():
			var shot: Node3D = shots[index]
			var travel_s := [0.4, 0.8, 0.4, 0.0]
			var speed := 16.0 if index == 0 else 5.0
			var expected_x := start[index].x + speed * float(travel_s[quarter])
			check(is_equal_approx(shot.position.x, expected_x) and is_equal_approx(shot.position.y, 0.58)
				and is_equal_approx(shot.position.z, start[index].z), "round speed, axis and height")
			positions.append([shot.position.x, shot.position.y, shot.position.z])
		var center_distance: float = shots[1].position.distance_to(shots[2].position)
		# Spherical bodies travel along X. Derive their world radius from the
		# authored sphere and its instance scale; R1 freezes the centre paths.
		var gap: float = center_distance
		for index in [1, 2]:
			var body: MeshInstance3D = shots[index].get_node("Body")
			gap -= body.mesh.radius * body.global_basis.x.length()
		check(is_equal_approx(center_distance, 1.40), "fixed Y/N centre spacing")
		samples_at_half_leg.append({"seconds": 0.4 * (quarter + 1), "player_y_n_xyz": positions,
			"y_n_center_distance": center_distance, "y_n_body_gap_units": gap})
	gallery.select_layout(0)
	check(not gallery.motion_playing, "exit moving sample")
	return {"positions": samples_at_half_leg}
