extends "res://scripts/world/room_shell.gd"

const Frames := preload("res://scripts/world/infection_config.gd")
const Spec := preload("res://scripts/recovery/recovery_space.gd")
const InfectionView := preload("res://scripts/world/infection_view.gd")
const Entity := preload("res://assets/functions/entity.gd")
const GridMask := preload("res://assets/effects/p2_d/grid_mask.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const CoreBody := preload("res://scripts/world/core_body.gd")
const BossView := preload("res://scripts/world/boss_view.gd")
const PORTAL_POINT := Vector3(0,0,-3)
const P03_POINT := Vector3(0,0,-8)

signal gate_opened(id: String, point: Vector3)

# Cell rectangles are sector-local, including the two threshold rows of each link.
const SCAN_LINKS := [Rect2i(-1,-10,3,4), Rect2i(-1,-27,3,4)]
const DATA_LINKS := [Rect2i(-1,-13,3,5), Rect2i(-1,-35,3,5),
	Rect2i(-4,-12,3,3), Rect2i(-4,-34,3,3), Rect2i(-1,-60,3,4)]
const PROCESS_LINKS := [Rect2i(-1,-13,3,5), Rect2i(-4,-12,3,3), Rect2i(-1,-34,3,4),
	Rect2i(11,-23,6,3)]
const SCAN_GATES := {"T1":-7, "T2_ENTRY":-10, "T2":-24, "STORY_ENTRY":-27}
const DATA_GATES := {"R1":-9, "R2_ENTRY":-13, "R2":-31, "R3_ENTRY":-35, "R3":-57}
const PROCESS_GATES := {"R4":-9, "R5_ENTRY":-13, "R5":-31, "R6_ENTRY":-34}
const SECTORS := {
	"SCAN":{"rooms":["T1","T2","STORY"],"links":SCAN_LINKS,"gates":SCAN_GATES,"views":["STORY"]},
	"DATA":{"rooms":["R1","R2","R3","REST"],"links":DATA_LINKS,"gates":DATA_GATES,
		"views":["R1","R2","LINK-02","LINK-03","R3","REST"]},
	"PROCESS":{"rooms":["R4","R5","R5-S","R6"],"links":PROCESS_LINKS,"gates":PROCESS_GATES,
		"views":["LINK-04","R5","R5-S","LINK-05","R6"]},
	"CORE":{"rooms":["ACCESS","B"],"links":[Rect2i(-1,-9,3,4)],
		"gates":{"ACCESS_EXIT":-6,"B_ENTRY":-9},"views":["ACCESS","B"]}}

# At 60 physics ticks/s the last 12 limited poses cover 0.20 s. Their
# mean rounds both ends of a pan and converges exactly after a stop.
const CAMERA_SAMPLES := 12
const PAN_SPEED := 27.0 # sector cells/s
const DEPTH_SPEED := 4.5 # framing depth units/s (see _place_camera)
# The 13x11 approach opens onto the full XL framing. Finish this larger
# depth change within the short repeat activation, with the same 12-pose filter.
const CORE_DEPTH_SPEED := 10.0

var card := ""
var origin_z := 0
var origin_x := 0
var sector := ""
var guard_integrity := 6
var _gate_views := {}
var _gate_masks := {}
var _opening := {}
var _views := {}
var _portal: Entity
var _views_root := Node3D.new()
var _camera_base := Vector3.ZERO
var _camera_view := Vector2.ZERO # sector focus Z, framing depth
var _focus_x := 0.0
var _limited_x := 0.0
var _recent_x := PackedFloat64Array()
var _limited_view := Vector2.ZERO
var _recent_views := PackedVector2Array()
var _camera_cursor := 0
var _camera_pending := 0
var _camera_seconds := 0.0
var _field_material: Material
var _source_mesh: Mesh
var _deck: StandardMaterial3D
var _closed := {}
var _boss_view: BossView
var core_radius := CoreBody.RECOMMENDED_RADIUS


static func create(spec) -> Node3D:
	if spec == null or not Frames.FRAMES.has(str(spec.card)):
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
	origin_x = int(Frames.origin(card).x)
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
	var rooms: Array = SECTORS[sector].rooms
	for id: String in rooms:
		var spec := Spec.new()
		spec.card = StringName(id)
		var size := spec.clear_size()
		var center := Frames.origin(id)
		var first := Vector2i(int(center.x) - floori(size.x * 0.5), int(center.z) - floori(size.y * 0.5))
		_add_floor(Rect2i(first, size), walkable)
	for link: Rect2i in SECTORS[sector].links:
		_add_floor(link, walkable)
	_build_edges(walkable)
	_build_doors()
	_box($Surround, "LowerField", Vector3(0,-4.95,-16), Vector3(145,0.4,145),
		_matte(Color("#999b92"), 0.94))
	_build_outer_decks(rooms)
	if sector in ["SCAN","PROCESS"]:
		_portal = Entity.new()
		if sector == "SCAN":
			_portal.name = "P-01"
			_portal.position = PORTAL_POINT + Vector3.BACK * float(Frames.FRAMES.STORY[1])
		else:
			_portal.name = "P-03"
			_portal.position = P03_POINT + Vector3.BACK * float(Frames.FRAMES.R6[1])
		_views_root.add_child(_portal)
		_portal.configure("portal")
	_place_frame()
	var depth := 21.0 if card in ["R3","R6"] else (13.0 if sector == "SCAN" or card == "REST" else 17.0)
	if sector == "CORE":
		depth = 25.0 if card == "B" else 11.0
	_camera_view = Vector2(origin_z, 9.0 if card == "STORY" else depth)
	_limited_view = _camera_view
	_recent_views.resize(CAMERA_SAMPLES)
	_recent_views.fill(_camera_view)
	_focus_x = origin_x
	_limited_x = _focus_x
	_recent_x.resize(CAMERA_SAMPLES)
	_recent_x.fill(_focus_x)
	_place_camera()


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
		var center := Frames.origin(id)
		var side := 11.0 if sector == "SCAN" else 14.0
		_box($Surround,id+"Spine",center+Vector3(-side,-3.1,-2),Vector3(2.2,3.1,5.8),strata)
		_box($Surround,id+"Leaf",center+Vector3(-side-1.9,-3.8,0),Vector3(1.0,1.7,6.2),strata)
		_box($Surround,id+"Slab",center+Vector3(side+1,-3.4,1),Vector3(3.9,2.4,6.4),strata)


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
	var rows: Dictionary = SECTORS[sector].gates
	var striped := ShaderMaterial.new()
	striped.shader = GATE_SHADER
	for id: String in rows:
		_add_door(id,Vector2i(0,rows[id]),false,striped)
	if sector == "PROCESS":
		_add_door("R5_SIDE",Vector2i(11,-22),true,striped)
		_add_door("R5-S_ENTRY",Vector2i(16,-22),true,striped)


func _add_door(id: String, center: Vector2i, lateral: bool, material: Material) -> void:
	var doorway := Node3D.new()
	doorway.name = id
	doorway.position = Vector3(center.x,0,center.y)
	if lateral:
		doorway.rotation.y = PI / 2.0
	$Gates.add_child(doorway)
	for x in range(-1,2):
		var block := MeshInstance3D.new()
		block.mesh = _source_mesh
		block.material_override = material
		block.position.x = x
		doorway.add_child(block)
	var mask := GridMask.new()
	mask.bind(doorway,true)
	_gate_views[id] = doorway
	_gate_masks[id] = mask
	_barrier($GateBarrier,id,center,Vector2i(1,3) if lateral else Vector2i(3,1))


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
			gate_opened.emit(id, _gate_views[id].global_position)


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
			var center: Vector3 = _gate_views[id].to_global(Vector3(i-1,0.46,0))
			event.clouds[i].sample(p,center,center)


func reframe(spec, _delta: Vector3) -> void:
	_set_frame(spec)
	_place_frame()
	# GameSession next translates the player and its aim point by this same
	# change of origin. The filter lives in sector coordinates throughout.
	_place_camera()


func _place_frame() -> void:
	for group in [$Floor,$Surround,$Walls,$Gates,$WallBarrier,$GateBarrier,_views_root]:
		group.position = Vector3(-origin_x,0,-origin_z)
	if is_instance_valid(_boss_view):
		get_node("CoreBody").position = CoreBody.REFERENCE_CENTER + Frames.origin("B") - Frames.origin(card)


func _crossing(distance: float, start: float, end: float, exit_id: String, entry_id := "") -> float:
	if _closed.get(entry_id, false):
		return 1.0
	if _closed.get(exit_id, true):
		return 0.0
	return clampf(inverse_lerp(start, end, distance), 0.0, 1.0)


func _camera_target() -> Vector2:
	var distance: float = -(get_node("Cleaner").position.z + origin_z)
	if sector == "SCAN":
		if _closed.get("STORY_ENTRY", false):
			return Vector2(-32, 9)
		var first := _crossing(distance, 1.75, 9.75, "T1", "T2_ENTRY")
		var story := _crossing(distance, 17.5, 25.5, "T2")
		var zoom := _crossing(distance, 24.5, 27.5, "T2")
		# Even a dash can start the closer composition only after the actual
		# pan has covered most of the distance to STORY.
		zoom = minf(zoom, smoothstep(28.0, 32.0, -_camera_view.x))
		return Vector2(-17.0 * first - 15.0 * story, lerpf(13.0, 9.0, zoom))
	if sector == "PROCESS":
		if card == "R5-S":
			return Vector2(-22,17)
		var guard := _crossing(distance, 1.75, 12.75, "R4", "R5_ENTRY")
		if card == "R6" and _closed.get("R6_ENTRY",false):
			return Vector2(-45,21)
		var r6 := _crossing(distance, 22.75, 34.0, "R5")
		var zoom := _crossing(distance, 23.5, 33.5, "R5")
		return Vector2(-22.0 * guard - 23.0 * r6, lerpf(17.0,21.0,zoom))
	if sector == "CORE":
		var blend := 1.0 if card == "B" else _crossing(distance,1.0,9.5,"ACCESS_EXIT")
		return Vector2(-22.0 * blend,lerpf(11.0,25.0,blend))
	var r2 := _crossing(distance, 1.75, 12.75, "R1", "R2_ENTRY")
	var last_link := _crossing(distance, 24.0, 33.0, "R2", "R3_ENTRY")
	var r3 := _crossing(distance, 26.0, 35.5, "R2", "R3_ENTRY")
	var depth := _crossing(distance, 25.0, 34.75, "R2", "R3_ENTRY")
	# Move towards the rest area across the exit, then ease into its S framing.
	var rest := _crossing(distance, 48.0, 62.0, "R3")
	var zoom_rest := _crossing(distance, 54.0, 63.0, "R3")
	return Vector2(-22.0 * r2 - 11.0 * last_link - 13.0 * r3 - 21.0 * rest,
		lerpf(17.0, 21.0, depth) - 8.0 * zoom_rest)


func _place_camera() -> void:
	camera.position = _camera_base * ((_camera_view.y + 4.0) / 21.0) + Vector3(_focus_x - origin_x,0,_camera_view.x - origin_z)
	camera.force_update_transform()


func boss_camera_settled() -> bool:
	return card == "B" and _camera_view == Vector2(-22,25) and _camera_pending == 0


func sync_boss(session) -> void:
	if not is_instance_valid(_boss_view):
		var body := CoreBody.create(core_radius)
		body.position = CoreBody.REFERENCE_CENTER + Frames.origin("B") - Frames.origin(card)
		add_child(body)
		_boss_view = BossView.new()
		add_child(_boss_view)
		_boss_view.setup(body.get_node("PandaCore"))
	_boss_view.sample(session)


func sample_core_breakdown(progress: float) -> void:
	if is_instance_valid(_boss_view):
		_boss_view.sample_breakdown(progress)


func _side_focus_target() -> float:
	if card not in ["R5","R5-S"] or _closed.get("R5_SIDE",true):
		return 0.0
	if card == "R5-S" and _closed.get("R5-S_ENTRY",false):
		return Frames.origin("R5-S").x
	var p: Vector3 = get_node("Cleaner").position
	var approach := clampf(inverse_lerp(6.0,19.0,p.x+origin_x),0,1)
	if card == "R5":
		approach *= 1.0 - smoothstep(1.5,5.0,absf(p.z))
	return Frames.origin("R5-S").x * approach


func advance_camera(delta: float) -> void:
	if delta <= 0.0:
		return
	var target := _camera_target()
	var target_x := _side_focus_target()
	if target != _limited_view or target_x != _limited_x:
		_limited_view.x = move_toward(_limited_view.x, target.x, PAN_SPEED * delta)
		var depth_speed := CORE_DEPTH_SPEED if sector == "CORE" else DEPTH_SPEED
		_limited_view.y = move_toward(_limited_view.y, target.y, depth_speed * delta)
		_limited_x = move_toward(_limited_x,target_x,PAN_SPEED * delta)
		_camera_pending = CAMERA_SAMPLES
	elif _camera_pending == 0:
		return
	_recent_views[_camera_cursor] = _limited_view
	_recent_x[_camera_cursor] = _limited_x
	_camera_cursor = (_camera_cursor + 1) % CAMERA_SAMPLES
	_camera_pending -= 1
	var next := _limited_view
	var next_x := _limited_x
	if _camera_pending > 0:
		next = Vector2.ZERO
		for pose in _recent_views:
			next += pose
		next /= CAMERA_SAMPLES
		next_x = 0.0
		for x in _recent_x:
			next_x += x
		next_x /= CAMERA_SAMPLES
	if next != _camera_view or next_x != _focus_x:
		_camera_view = next
		_focus_x = next_x
		_place_camera()
		get_node("Cleaner")._update_aim()


func sync_space(grid, seconds: float) -> void:
	advance_camera(seconds - _camera_seconds)
	_camera_seconds = seconds
	_sample_doors(seconds)
	for id: String in SECTORS[sector].views:
		# The L room cannot enter the frustum during R1 or LINK-02. Delay
		# its six infection views until the player reaches the adjacent room.
		if id == "R3" and card in ["R1","LINK-02"]:
			continue
		if id == "REST" and card not in ["R3","REST"]:
			continue
		if id == "R5" and card == "R4" and grid.room_terminal("R4") != "success":
			continue
		if id == "R5-S" and grid.room_terminal("R5") != "success":
			continue
		if id in ["LINK-05","R6"] and card not in ["R5","LINK-05","R6"]:
			continue
		if not _views.has(id) and id != card:
			var view := InfectionView.new()
			view.name = id
			view.position = Frames.origin(id)
			_views_root.add_child(view)
			view.setup(grid,id)
			_views[id] = view
		if _views.has(id):
			var view: InfectionView = _views[id]
			view.visible = id != card
			if view.visible and id == "R5":
				view.sync(seconds,guard_integrity,"",Vector3.ZERO,false,false)
			elif view.visible:
				view.sync(seconds)
	if is_instance_valid(_portal):
		var state: String = grid.function_state(str(_portal.name))
		if _portal.state != state:
			_portal.set_state(state)
		_portal.sample(seconds)
