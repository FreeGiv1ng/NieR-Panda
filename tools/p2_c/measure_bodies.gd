extends SceneTree

# Run this probe against either revision with --script and an output JSON path.
# Imported model vertices are measured after all wrapper and mesh transforms.
const ASSETS := [
	"models/p2_c/sphere", "projectiles/p2_c/y", "projectiles/p2_c/n",
	"projectiles/p2_c/player", "models/p2_c/cleaner", "models/p2_c/block_black",
	"models/p2_c/block_shield", "models/p2_c/cylinder"
]


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass a destination JSON file after --")
		quit(1)
		return
	var records := {}
	for path: String in ASSETS:
		var actor := (load("res://assets/" + path + ".tscn") as PackedScene).instantiate() as Node3D
		root.add_child(actor)
		var low := Vector3(INF, INF, INF)
		var high := -low
		var count := 0
		var scales := {}
		for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
			if path.begins_with("projectiles/") and part.name != &"Body":
				continue
			var scale_world := part.global_basis.get_scale()
			scales[str(part.name)] = [scale_world.x, scale_world.y, scale_world.z]
			for surface in part.mesh.get_surface_count():
				var vertices: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for vertex in vertices:
					var world := part.to_global(vertex)
					low = low.min(world)
					high = high.max(world)
				count += vertices.size()
		if count == 0:
			push_error("Missing body vertices for " + path)
			quit(1)
			return
		var size := high - low
		records[path] = {"size_xyz": [size.x, size.y, size.z], "vertices": count, "scale_by_part": scales,
			"collision_shapes": actor.find_children("*", "CollisionShape3D", true, false).size()}
		actor.free()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if not file:
		push_error("Cannot write body measurements")
		quit(1)
		return
	file.store_line(JSON.stringify(records, "  "))
	file.close()
	quit()
