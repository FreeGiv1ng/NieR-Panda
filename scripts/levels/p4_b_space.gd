extends "res://scripts/world/room_shell.gd"

const Frames := preload("res://scripts/world/infection_config.gd")
const Spec := preload("res://scripts/recovery/recovery_space.gd")
const InfectionView := preload("res://scripts/world/infection_view.gd")
const Entity := preload("res://assets/functions/entity.gd")
const GridMask := preload("res://assets/effects/p2_d/grid_mask.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const PORTAL_POINT := Vector3(0,0,-3)

# Cell rectangles are sector-local, including the two threshold rows of each link.
const SCAN_LINKS := [Rect2i(-1,-10,3,4), Rect2i(-1,-27,3,4)]
const DATA_LINKS := [Rect2i(-1,-13,3,5), Rect2i(-1,-35,3,5),
	Rect2i(-4,-12,3,3), Rect2i(-4,-34,3,3)]
const SCAN_GATES := {"T1":-7, "T2_ENTRY":-10, "T2":-24, "STORY_ENTRY":-27}
const DATA_GATES := {"R1":-9, "R2_ENTRY":-13, "R2":-31}
const SCAN_VIEWS := ["STORY"]
const DATA_VIEWS := ["R1","R2","LINK-02","LINK-03"]

var card := ""
var origin_z := 0
var sector := ""
var _gate_views := {}
var _gate_masks := {}
var _opening := {}
var _views := {}
var _portal: Entity
var _views_root := Node3D.new()
var _camera_base := Vector3.ZERO
var _field_material: Material
var _source_mesh: Mesh
var _deck: StandardMaterial3D
var _closed := {}


static func create(spec) -> Node3D:
	if spec == null or str(spec.card) not in ["T1","T2","STORY","R1","LINK-02","R2","LINK-03"]:
		return null
	var packed: PackedScene = load("res://scenes/world/p4_b_space.tscn")
	var room = packed.instantiate()
	room._set_frame(spec)
	room.get_node("Cleaner").position = spec.start_position()
	return room


func _set_frame(spec) -> void:
	card = str(spec.card)
	var frame: Array = Frames.FRAMES[card]
	sector = frame[0]
	origin_z = frame[1]
	var size: Vector2i = spec.clear_size()
	clear_columns = size.x
	clear_rows = size.y


func _ready() -> void:
	var source := BLOCK_SOURCE.instantiate()
	_source_mesh = (source.find_child("Cube_Bevel", true, false) as MeshInstance3D).mesh
	source.free()
	_field_material = $Floor.material_override
	_deck = _matte(Color("#767670"), 0.84)
	_camera_base = camera.position
	_views_root.name = "SectorFunctions"
	add_child(_views_root)
	for id in ["WallBarrier","GateBarrier"]:
		var body := StaticBody3D.new()
		body.name = id
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)

	var walkable := {}
	var rooms := ["T1","T2","STORY"] if sector == "SCAN" else ["R1","R2"]
	for id: String in rooms:
		var spec := Spec.new()
		spec.card = StringName(id)
		var size := spec.clear_size()
		var center_z: int = Frames.FRAMES[id][1]
		var first := Vector2i(-floori(size.x * 0.5), center_z - floori(size.y * 0.5))
		_add_floor(Rect2i(first, size), walkable)
	for link: Rect2i in SCAN_LINKS if sector == "SCAN" else DATA_LINKS:
		_add_floor(link, walkable)
	_build_edges(walkable)
	_build_doors()
	_box($Surround, "LowerField", Vector3(0,-4.95,-16), Vector3(145,0.4,145),
		_matte(Color("#999b92"), 0.94))
	_build_outer_decks(rooms)
	if sector == "SCAN":
		_portal = Entity.new()
		_portal.name = "P-01"
		_portal.position = PORTAL_POINT + Vector3.BACK * float(Frames.FRAMES.STORY[1])
		_views_root.add_child(_portal)
		_portal.configure("portal")
	else:
		# The last threshold meets an opaque wall at -35.5. There is no R3 room.
		var boundary := Label3D.new()
		boundary.name = "DeliveryBoundary"
		boundary.text = "LINK-03   /   R3 接口"
		boundary.position = Vector3(0,1.3,-36)
		boundary.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		boundary.pixel_size = 0.008
		boundary.font_size = 38
		boundary.outline_size = 4
		_views_root.add_child(boundary)
	_place_frame()
	_update_camera()


func _add_floor(area: Rect2i, walkable: Dictionary) -> void:
	for z in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			walkable[Vector2i(x,z)] = true
	var center := Vector2(area.position) + (Vector2(area.size) - Vector2.ONE)*0.5
	var plane := PlaneMesh.new()
	plane.size = Vector2(area.size)
	var tile := MeshInstance3D.new()
	tile.mesh = plane
	tile.material_override = _field_material
	tile.position = Vector3(center.x,0,center.y)
	$Floor.add_child(tile)
	_box($Surround,"Deck_%d_%d" % [area.position.x,area.position.y],
		tile.position + Vector3.DOWN * 0.17, Vector3(area.size.x,0.32,area.size.y), _deck)


func _build_outer_decks(rooms: Array) -> void:
	var strata := _matte(Color("#8c8d85"),0.88)
	for id: String in rooms:
		var z: int = Frames.FRAMES[id][1]
		var side := 14.0 if sector == "DATA" else 11.0
		_box($Surround,id+"Spine",Vector3(-side,-3.1,z-2),Vector3(2.2,3.1,5.8),strata)
		_box($Surround,id+"Leaf",Vector3(-side-1.9,-3.8,z),Vector3(1.0,1.7,6.2),strata)
		_box($Surround,id+"Slab",Vector3(side+1,-3.4,z+1),Vector3(3.9,2.4,6.4),strata)


func _build_edges(walkable: Dictionary) -> void:
	# The perimeter of the union leaves the three-cell doorways and the side
	# of each repair bay open. Each visible cube has the frozen bevel mesh.
	var edges := {}
	for tile: Vector2i in walkable:
		for dz in range(-1,2):
			for dx in range(-1,2):
				var other := tile + Vector2i(dx,dz)
				if not walkable.has(other):
					edges[other] = true
	_blocks($Walls,edges.keys(),_matte(Color("#edece7"),0.67,0.24))
	# Merge contiguous boxes into straight runs. Movement slides over the
	# joints and the bullet swept geometry consumes the same collision shapes.
	var order := edges.keys()
	order.sort()
	for first: Vector2i in order:
		if not edges.has(first):
			continue
		var end := first
		var axis := Vector2i.DOWN if edges.has(first + Vector2i.DOWN) else Vector2i.RIGHT
		while edges.erase(end):
			end += axis
		end -= axis
		var mid := (Vector2(first) + Vector2(end))*0.5
		_barrier($WallBarrier, "Run_%d_%d" % [first.x,first.y], mid, end-first+Vector2i.ONE)


func _blocks(parent: Node3D, tiles: Array, material: Material) -> MultiMeshInstance3D:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = _source_mesh
	instances.instance_count = tiles.size()
	for i in tiles.size():
		var tile: Vector2i = tiles[i]
		instances.set_instance_transform(i,Transform3D(Basis.IDENTITY, Vector3(tile.x,0,tile.y)))
	var view := MultiMeshInstance3D.new()
	view.multimesh = instances
	view.material_override = material
	parent.add_child(view)
	return view


func _barrier(body: StaticBody3D, id: String, mid: Vector2, size: Vector2i) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = Vector3(size.x,1,size.y)
	var collision := CollisionShape3D.new()
	collision.name = id
	collision.shape = box
	collision.position = Vector3(mid.x,0.5,mid.y)
	body.add_child(collision)
	return collision


func _build_doors() -> void:
	var rows := SCAN_GATES if sector == "SCAN" else DATA_GATES
	var striped := ShaderMaterial.new()
	striped.shader = GATE_SHADER
	for id: String in rows:
		var z: int = rows[id]
		var doorway := Node3D.new()
		doorway.name = id
		doorway.position.z = z
		$Gates.add_child(doorway)
		for x in range(-1,2):
			var block := MeshInstance3D.new()
			block.mesh = _source_mesh
			block.material_override = striped
			block.position.x = x
			doorway.add_child(block)
		var mask := GridMask.new()
		mask.bind(doorway,true)
		_gate_views[id] = doorway
		_gate_masks[id] = mask
		_barrier($GateBarrier,id,Vector2(0,z),Vector2i(3,1))


func set_gates(closed: Dictionary) -> void:
	for id: String in _gate_views:
		var state := bool(closed.get(id,false))
		if _closed.has(id) and _closed[id] == state:
			continue
		var opening := bool(_closed.get(id,false)) and not state
		if _opening.has(id):
			_finish_opening(id)
		_closed[id] = state
		_gate_views[id].visible = state or opening
		_gate_masks[id].set_progress(0.57 if opening else 0.0)
		($GateBarrier.get_node(NodePath(id)) as CollisionShape3D).disabled = not state
		if opening:
			var clouds := []
			for x in range(-1,2):
				var cloud := Fragments.new()
				_gate_views[id].add_child(cloud)
				cloud.configure(&"dissolve",6,Color("#edece7"),Color("#ac3831"),0.082,0.84,id.hash()+x)
				clouds.append(cloud)
			_opening[id] = {"start":-1.0,"clouds":clouds}


func _finish_opening(id: String) -> void:
	for cloud: Fragments in _opening[id].clouds:
		cloud.free()
	_opening.erase(id)
	_gate_views[id].hide()


func _sample_doors(seconds: float) -> void:
	for id: String in _opening.keys():
		var event: Dictionary = _opening[id]
		if event.start < 0.0:
			event.start = seconds
		var p := clampf((seconds-event.start)/0.30,0.0,1.0)
		if p >= 1.0:
			_finish_opening(id)
			continue
		_gate_masks[id].set_progress(lerpf(0.57,1.0,p))
		for i in event.clouds.size():
			var center: Vector3 = _gate_views[id].global_position + Vector3(i-1,0.46,0)
			event.clouds[i].sample(p,center,center)


func reframe(spec, _delta: Vector3) -> void:
	_set_frame(spec)
	_place_frame()


func _place_frame() -> void:
	for group in [$Floor,$Surround,$Walls,$Gates,$WallBarrier,$GateBarrier,_views_root]:
		group.position.z = -origin_z


func _update_camera() -> void:
	var z: float = get_node("Cleaner").position.z + origin_z
	var focus := 0.0
	var depth := 13.0
	if sector == "SCAN":
		var first := smoothstep(6.5,10.5,-z)
		var second := smoothstep(23.5,27.5,-z)
		focus = -17.0*first - 15.0*second
		depth = lerpf(13,9,second)
	else:
		focus = -22.0*smoothstep(8.5,13.5,-z) - 11.0*smoothstep(30.5,34.5,-z)
		depth = 17.0
	var next := _camera_base*((depth+4.0)/21.0) + Vector3.BACK*(focus-origin_z)
	if camera.position != next:
		camera.position = next
		camera.force_update_transform()
		get_node("Cleaner")._update_aim()


func sync_space(grid, seconds: float) -> void:
	_update_camera()
	_sample_doors(seconds)
	for id: String in SCAN_VIEWS if sector == "SCAN" else DATA_VIEWS:
		if not _views.has(id) and id != card:
			var view := InfectionView.new()
			view.name = id
			view.position.z = Frames.FRAMES[id][1]
			_views_root.add_child(view)
			view.setup(grid,id)
			_views[id] = view
		if _views.has(id):
			var view: InfectionView = _views[id]
			view.visible = id != card
			if view.visible:
				view.sync(seconds)
	if is_instance_valid(_portal):
		var state: String = grid.function_state("P-01")
		if _portal.state != state:
			_portal.set_state(state)
		_portal.sample(seconds)
