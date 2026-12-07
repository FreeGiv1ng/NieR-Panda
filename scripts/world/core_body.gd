extends StaticBody3D

const VISUAL := preload("res://assets/boss/panda_core.tscn")
const REFERENCE_CENTER := Vector3(0,0,-2)
const RECOMMENDED_RADIUS := 1.50


# The room owns this stationary movement body. Damage queries and projectile
# launchers read their own model references; neither registers a combat target.
static func spawn(room: Node3D, radius := RECOMMENDED_RADIUS, location := REFERENCE_CENTER) -> StaticBody3D:
	if room == null or not room.has_node("Cleaner") or room.has_node("CoreBody"):
		return null
	if not is_finite(radius) or radius <= 0 or not location.is_finite() or location.y != 0:
		return null
	var extent := Vector2(float(room.get("clear_columns")),float(room.get("clear_rows"))) * 0.5
	if absf(location.x) + radius > extent.x or absf(location.z) + radius > extent.y:
		return null
	var player := room.get_node("Cleaner") as CharacterBody3D
	var spawn_point := legal_position(player.position,location,radius,player.get("movement_radius"),extent)
	if not spawn_point.is_finite():
		return null
	var body := create(radius)
	body.position = location
	room.add_child(body)
	player.position = spawn_point
	return body


# Joined sectors place the body once, before the player walks into its room.
# Only a standalone arena deployment needs to repair an initial overlap.
static func create(radius: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "CoreBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var visual: Node3D = VISUAL.instantiate()
	body.add_child(visual)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 3.0
	var collider := CollisionShape3D.new()
	collider.name = "Movement"
	collider.shape = shape
	collider.position.y = shape.height * 0.5
	body.add_child(collider)
	return body


# Used only when deploying or rebuilding the arena. Find a legal point in
# the clear room rectangle outside the combined player/body footprint.
static func legal_position(point: Vector3, center: Vector3, radius: float, player_radius: float,
		half_size: Vector2) -> Vector3:
	if not point.is_finite():
		return Vector3.INF
	var bounds := half_size - Vector2.ONE * (player_radius + 0.002)
	var start := Vector2(point.x,point.z).clamp(-bounds,bounds)
	var core := Vector2(center.x,center.z)
	var gap := radius + player_radius + 0.002
	if start.distance_to(core) >= gap:
		return Vector3(start.x,0,start.y)
	var away := core.direction_to(start)
	if away.is_zero_approx():
		away = Vector2.DOWN
	# When the nearest radial exit is pinched by a wall, try both adjacent
	# directions in increasing angle rather than pushing into that wall.
	for i in 33:
		var angle := ceilf(float(i) * 0.5) * TAU / 32.0 * (-1 if i%2 else 1)
		var p := core + away.rotated(angle) * gap
		if absf(p.x) <= bounds.x and absf(p.y) <= bounds.y:
			return Vector3(p.x,0,p.y)
	return Vector3.INF
