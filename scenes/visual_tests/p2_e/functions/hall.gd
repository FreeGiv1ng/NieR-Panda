extends "res://scenes/visual_tests/p2_b/room.gd"

# Local coordinates relative to the preceding M room. The displayed floor
# includes two short slices of the adjacent rooms for an open cross-section.
var has_annex := true
var floor_cells := {}
var z_first: int
const CP03_MOUNT := Vector3(-2.20, 1.0, -10.0)

func _ready() -> void:
	clear_columns = 3
	clear_rows = 5 if has_annex else 4
	z_first = -13 if has_annex else -12
	var last := -9
	var surface: Material = $Floor.material_override
	var deck := _matte(Color("#767670"), 0.84)
	var wall := _matte(Color("#edece7"), 0.67, 0.24)
	_section("Main", -1, 1, z_first, last, surface, deck)
	if has_annex:
		_section("Bay", -4, -2, -12, -10, surface, deck)
	_section("FarSlice", -5, 5, z_first - 2, z_first - 1, surface, deck)
	_section("NearSlice", -5, 5, last + 1, last + 2, surface, deck)
	var prototype := BLOCK_SOURCE.instantiate()
	var wall_mesh: Mesh = prototype.find_child("Cube_Bevel", true, false).mesh
	prototype.free()
	var built := {}
	for cell: Vector2i in floor_cells:
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
				Vector2i(-1,-1), Vector2i(-1,1), Vector2i(1,-1), Vector2i(1,1)]:
			var neighbor: Vector2i = cell + step
			if neighbor.y < z_first - 2 or neighbor.y > last + 2 or floor_cells.has(neighbor) or built.has(neighbor):
				continue
			built[neighbor] = true
			var tile := MeshInstance3D.new()
			tile.name = "Cell_%s_%s" % [neighbor.x,neighbor.y]
			tile.mesh = wall_mesh
			tile.material_override = wall
			tile.position = Vector3(neighbor.x,0,neighbor.y)
			$Walls.add_child(tile)
	_box($Surround, "LowerField", Vector3(0,-5,-11), Vector3(140,0.4,140), _matte(Color("#999b92"),0.94))
	if not has_annex:
		# Match the snapshot's stacked bars at the logical center and connect
		# them to the wall instrument with a flush, nonblocking inlay.
		var mark := _matte(Color("#76928b"), 0.87)
		for i in 3:
			_box($Floor, "SnapshotTrace%d" % i, Vector3(0,0.005,-10.12+0.12*i),
				Vector3(0.38-0.06*i,0.008,0.052), mark)
		_box($Floor, "InstrumentTrace", Vector3(-0.85,0.005,-10.0), Vector3(1.30,0.008,0.044), mark)
	var target := Vector3(-1.0 if has_annex else 0.0, 0, -10.5)
	camera.position = target + camera.basis.z * 18.0

func _section(label: String, x0: int, x1: int, z0: int, z1: int, surface: Material, deck: Material) -> void:
	var size := Vector2(x1-x0+1, z1-z0+1)
	var center := Vector3((x0+x1)*0.5,0,(z0+z1)*0.5)
	var mesh := PlaneMesh.new()
	mesh.size = size
	var floor_part := MeshInstance3D.new()
	floor_part.name = label
	floor_part.mesh = mesh
	floor_part.material_override = surface
	floor_part.position = center
	$Floor.add_child(floor_part)
	_box($Surround, label+"Deck", center - Vector3.UP * 0.17, Vector3(size.x,0.30,size.y), deck)
	for z in range(z0,z1+1):
		for x in range(x0,x1+1):
			floor_cells[Vector2i(x,z)] = true
