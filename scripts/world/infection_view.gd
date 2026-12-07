extends Node3D

const World := preload("res://scripts/world/infection_world.gd")
const Config := preload("res://scripts/world/infection_config.gd")
const Region := preload("res://assets/infection/region.gd")
const Entity := preload("res://assets/functions/entity.gd")
# This P2 drawing has no timer or game state. The real ledger decides receipt.
const SupplyVisual := preload("res://scenes/visual_tests/p2_e/functions/supply.gd")
const GUARD_BLOCK_RADIUS := 0.60 # D05 B movement fixture, independent of projectile eligibility.
var grid: World
var room := ""
var regions := {}
var functions := {}
var blocker: StaticBody3D
var _seen_revision := -1
var _supply: SupplyVisual
var _state_times := {}


func setup(world: World, room_id: String) -> void:
	for child in get_children():
		child.free()
	regions.clear()
	functions.clear()
	_state_times.clear()
	blocker = null
	_supply = null
	_seen_revision = -1
	grid = world
	room = room_id
	for id: String in grid.zones:
		var zone: Dictionary = grid.zones[id]
		if id == "REST.F" and not grid.capacity_content_enabled:
			continue
		if zone.room != room or (zone.original.is_empty() and id != "R3.S"):
			continue
		var region := Region.new()
		region.name = id.replace(".","_")
		region.position = Vector3(zone.center.x,0,zone.center.y)
		add_child(region)
		region.configure(zone.kind,zone.original,id == "R3.S")
		# The file mesh is the anchor indicator at R1's cell center.
		region.anchor.visible = not Config.FUNCTIONS.has(id)
		regions[id] = region
	for id: String in Config.FUNCTIONS:
		var row: Array = Config.FUNCTIONS[id]
		if id in Config.SHOULD and not grid.capacity_content_enabled:
			continue
		if grid.function_room(id) != room or row[2] == null:
			continue
		var obj := Entity.new()
		obj.name = "Function_" + id.replace(".","_")
		var center := Vector2(grid.zones[row[2]].center) if row[2] is String else Vector2(row[2])
		obj.position = Vector3(center.x,0,center.y)
		add_child(obj)
		obj.configure(row[0], id == "CP-03")
		functions[id] = obj
		_state_times[id] = 0.0
	if room == "R5":
		_supply = SupplyVisual.new()
		_supply.name = "SupplyArea"
		add_child(_supply)
	sync(0.0)


func set_guard_blocking(enabled: bool) -> void:
	if not enabled or room != "R5":
		if is_instance_valid(blocker):
			blocker.free()
			blocker = null
		return
	if is_instance_valid(blocker):
		return
	blocker = StaticBody3D.new()
	blocker.name = "GuardianMovementBlocker"
	blocker.collision_layer = 1
	blocker.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = GUARD_BLOCK_RADIUS
	shape.height = 1.1
	var hit := CollisionShape3D.new()
	hit.shape = shape
	blocker.add_child(hit)
	add_child(blocker)
	blocker.position = functions["R5"].position + Vector3.UP * 0.55


func sync(seconds: float, integrity: int = 6, guardian_status: String = "",
		player_position: Vector3 = Vector3.ZERO, supplied: bool = false, guard_running := true) -> void:
	for id in regions:
		var region: Region = regions[id]
		if grid.revision != _seen_revision:
			var live := grid.room_terminal(room) == "active"
			region.tiles.set_instance_shader_parameter("infection_kind", region.kind if live else 0)
			region.set_state(grid.remaining(id),grid.infected(id))
			if region.source:
				region.anchor.get_node("SourcePulse").visible = grid.source_active(room)
		region.sample(seconds)
	for id in functions:
		var obj: Entity = functions[id]
		var state := grid.function_state(id)
		if id == "R5":
			if integrity <= 0:
				state = "destroyed"
			elif guardian_status in ["success","stable"] or grid.room_terminal(room) == "success":
				state = "stable"
			elif integrity <= 2:
				state = "low"
			elif guardian_status == "hit" or (obj.integrity != integrity and integrity < 6):
				state = "hit"
			elif obj.state == "hit" and seconds-float(_state_times[id]) < 0.72:
				state = "hit"
		if obj.state != state or (id == "R5" and obj.integrity != integrity):
			obj.set_state(state,integrity)
			_state_times[id] = seconds
		obj.sample(seconds-float(_state_times[id]))
	if is_instance_valid(_supply):
		_supply.set_supply(guard_running and grid.room_terminal(room) == "active",player_position,seconds)
		_supply.receiving = supplied and _supply.active
		_supply.receiver.visible = _supply.receiving
	_seen_revision = grid.revision
