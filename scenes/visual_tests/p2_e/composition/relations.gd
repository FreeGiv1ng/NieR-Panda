extends "res://scenes/visual_tests/p2_d/event_demo.gd"

# Adapt the archived fragments, reconstruction mask and four-corner footprint
# to the two actual actors and the authored candidate in this room.
const GRID := preload("res://assets/boss/protection_grid.gdshader")
var source: Node3D
var protected_target: Node3D
var child: Node3D
var spawn_at: Vector3
var shell := MeshInstance3D.new()
var parts: Array[MeshInstance3D] = []
var originals: Array[Material] = []
var white := StandardMaterial3D.new()
var linked := false


func configure_pair(core: Node3D, target: Node3D, clone: Node3D) -> void:
	source = core
	protected_target = target
	child = clone
	spawn_at = child.position
	actors.spawn = child
	_bind("spawn")
	_build_bracket()
	actors.bracket.position = spawn_at
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in target.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		parts.append(mesh)
		originals.append(mesh.material_override)
		var box: AABB = (target.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	white.albedo_color = Color("#e5e5df")
	white.roughness = 0.76
	white.metallic_specular = 0.22
	var globe := SphereMesh.new()
	globe.radius = 0.5
	globe.height = 1.0
	# The Boss shader draws 24 x 14 wires on the three-cell core. This same
	# shader sees half a UV tile on the small target, yielding 12 x 7 wires.
	var arrays := globe.get_mesh_arrays()
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in uvs.size():
		uvs[i] *= 0.5
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var grid_mesh := ArrayMesh.new()
	grid_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	shell.mesh = grid_mesh
	var grid := ShaderMaterial.new()
	grid.shader = GRID
	shell.material_override = grid
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.name = "LiveProtectionGrid"
	target.add_child(shell)
	shell.position = bounds.get_center()
	# A black sphere fits its unit ellipsoid; the rectangular target has corners.
	var extra := 1.06 if target.scene_file_path.ends_with("sphere.tscn") else 1.42
	shell.scale = bounds.size * extra


func pose_pair(t: float) -> void:
	linked = t < 2.80
	source.visible = linked
	shell.visible = linked
	for i in parts.size():
		parts[i].material_override = white if linked else originals[i]
	var a := source.position + Vector3.UP * 0.76
	var b := protected_target.position + Vector3.UP * 0.56
	var packet := fposmod(t, 0.93) / 0.69 if linked else 1.0
	_cloud("connection", &"transfer", packet, a, b, 12,
			Color("#65696a"),Color("#8ca7b4"),0.17,0.14)
	var birth := 1.65
	var notice := 0.52
	spawn_state = "idle" if t < notice else ("telegraph" if t < birth else "active")
	var assembling := spawn_state == "telegraph"
	child.visible = spawn_state != "idle"
	actors.bracket.visible = assembling
	var p := clampf((t - notice) / (birth - notice), 0, 1)
	masks.spawn.set_progress(1.0 - 0.72 * smoothstep(0.09, 0.87, p) if assembling else 0.0)
	child.position = spawn_at
	var player: Vector3 = get_parent().space.actors.CLEANER.position
	child.position = spawn_at.move_toward(player, maxf(0.0, t - birth) * 0.8)
	child.look_at(Vector3(player.x,child.position.y,player.z), Vector3.UP)
	var launch := spawn_at + Vector3.UP * 0.38
	_cloud("assembly", &"reconstruct", p if assembling else 1.0, launch, launch,
			26, INK, GRAPHITE, 0.091, 1.35)
