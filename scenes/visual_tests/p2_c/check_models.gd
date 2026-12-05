extends SceneTree

const BASE := "res://assets/models/p2_c/"
const EXPECTED := {
	"cleaner": Vector3(0.94, 0.24, 0.98),
	"block_black": Vector3(0.82, 0.64, 1.25),
	"block_shield": Vector3(0.82, 0.64, 1.25),
	"cylinder": Vector3(1.0, 0.77, 1.0),
	"sphere": Vector3(1.18, 1.18, 1.18)
}
const EPS := 0.001
var failures: Array[String] = []
var records := {}


func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func run() -> void:
	for name: String in EXPECTED:
		var packed := load(BASE + name + ".tscn") as PackedScene
		verify(packed != null, name + ": missing wrapper")
		if packed == null:
			continue
		var wrapper := packed.instantiate() as Node3D
		root.add_child(wrapper)
		inspect(name, wrapper)
		wrapper.free()
	var args := OS.get_cmdline_user_args()
	if args.size() == 1:
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		verify(file != null, "cannot write requested report")
		if file != null:
			file.store_string(JSON.stringify({"engine": Engine.get_version_info().string,
				"failures": failures, "models": records}, "  ") + "\n")
	print("P2-C model checks failures=", failures.size())
	quit(0 if failures.is_empty() else 1)


func inspect(name: String, wrapper: Node3D) -> void:
	verify(wrapper.transform.is_equal_approx(Transform3D.IDENTITY), name + ": wrapper transform")
	verify(wrapper.find_children("*", "CollisionObject3D", true, false).is_empty(), name + ": collision object")
	var meshes := wrapper.find_children("*", "MeshInstance3D", true, false)
	var materials := {}
	var vertex_count := 0
	var triangles := 0
	var bounds := AABB()
	var joint := {}
	var tip_found := false
	var radial_count := 0
	for node in meshes:
		var part := node as MeshInstance3D
		verify(part.global_transform.is_equal_approx(Transform3D.IDENTITY), name + ": part transform")
		var box := part.mesh.get_aabb()
		bounds = box if vertex_count == 0 else bounds.merge(box)
		verify(part.mesh.get_surface_count() == 1, name + ": surfaces")
		var mat := part.get_active_material(0) as BaseMaterial3D
		verify(mat != null, name + ": missing material")
		if mat == null:
			continue
		materials[str(part.name)] = mat.resource_name
		var arrays := part.mesh.surface_get_arrays(0)
		var coords: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		verify(normals.size() == coords.size(), name + ": normal array")
		vertex_count += coords.size()
		triangles += indices.size() / 3
		var corners := {}
		var valid_normals := true
		for i in range(mini(coords.size(), normals.size())):
			var p := coords[i]
			var n := normals[i]
			valid_normals = valid_normals and absf(n.length() - 1.0) < 0.003
			if name == "cylinder" and absf(n.y) < 0.01:
				radial_count += 1
				valid_normals = valid_normals and n.dot(Vector3(p.x, 0, p.z).normalized()) > 0.998
			if name.begins_with("block_"):
				if absf(p.z + 0.105) < EPS and absf(absf(p.x)-0.41) < EPS and (absf(p.y) < EPS or absf(p.y-0.64) < EPS):
					corners[Vector2i(signi(roundi(p.x * 100)), roundi(p.y / 0.64))] = true
				if part.name == &"PyramidFront" and p.distance_to(Vector3(0, 0.32, -0.625)) < EPS:
					tip_found = true
		verify(valid_normals, name + ": normal directions")
		if name.begins_with("block_"):
			joint[str(part.name)] = corners.size()
	var wanted: Vector3 = EXPECTED[name]
	verify(bounds.size.distance_to(wanted) < EPS and bounds.position.distance_to(
		Vector3(-wanted.x/2, 0, -wanted.z/2)) < EPS, name + ": root or dimensions " + str(bounds))
	if name.begins_with("block_"):
		verify(joint == {"BlockBody": 4, "PyramidFront": 4} and tip_found, name + ": seam / apex")
		var tip_material := "ShieldPorcelain" if name == "block_shield" else "CarbonBlack"
		verify(materials == {"BlockBody": "CarbonBlack", "PyramidFront": tip_material}, name + ": part materials")
	if name == "cleaner":
		verify(materials.size() == 6 and materials.values().count("PorcelainShell") == 3
			and materials.values().count("GraphiteChassis") == 3, name + ": shell / chassis")
		verify(wrapper.get_node("Center").position.is_equal_approx(Vector3(0,0.12,0))
			and wrapper.get_node("Muzzle").position.z < wrapper.get_node("Forward").position.z
			and wrapper.get_node("Forward").position.z < 0, name + ": reference markers")
	if name == "cylinder":
		verify(radial_count >= 96, name + ": smooth sides")
	records[name] = {"bounds": str(bounds), "material_by_part": materials, "vertices": vertex_count,
		"triangles": triangles, "joint_corners_by_part": joint, "forward_apex": tip_found if not joint.is_empty() else null,
		"radial_side_normals": radial_count if name == "cylinder" else null}
