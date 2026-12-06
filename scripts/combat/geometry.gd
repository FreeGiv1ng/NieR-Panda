extends RefCounted

# XZ footprints of the P2-C body meshes. Coordinates are world units; all
# entry times below are fractions of the supplied displacements, inclusive.
const HALF_LENGTH := 0.26
const HALF_WIDTH := 0.11
const ORB_RADIUS := 0.4425
const EPS := 0.0000005


static func circle_entry(start: Vector2, delta: Vector2, radius: float) -> float:
	var c := float(start.x) * start.x + float(start.y) * start.y - radius * radius
	if c <= EPS * maxf(radius * 2.0, EPS):
		return 0.0
	var a := float(delta.x) * delta.x + float(delta.y) * delta.y
	var b := float(start.x) * delta.x + float(start.y) * delta.y
	if a == 0.0 or b >= 0.0:
		return -1.0
	# Cross-product form avoids cancellation at high speed on a grazing path.
	var cross := float(start.x) * delta.y - float(start.y) * delta.x
	var disc := a * radius * radius - cross * cross
	if disc < -a * EPS * maxf(2.0 * radius, EPS):
		return -1.0
	var t := c / (-b + sqrt(maxf(disc, 0.0)))
	return clampf(t, 0, 1) if t <= 1.0 + EPS / sqrt(a) else -1.0


static func box_circle_entry(center: Vector2, delta: Vector2, forward: Vector2,
		circle: Vector2, circle_delta: Vector2, radius: float) -> float:
	# Minkowski rounded rectangle: four corner discs plus face strips.
	var side := forward.orthogonal()
	var offset := circle - center
	var relative := circle_delta - delta
	var p := Vector2(offset.dot(side), offset.dot(forward))
	var v := Vector2(relative.dot(side), relative.dot(forward))
	var half := Vector2(HALF_WIDTH, HALF_LENGTH)
	if p.distance_to(p.clamp(-half, half)) <= radius + EPS:
		return 0.0
	var earliest := 2.0
	for axis in 2:
		if v[axis] == 0.0:
			continue
		var t := (-signf(v[axis]) * (half[axis] + radius) - p[axis]) / v[axis]
		if t >= 0 and t <= 1 and absf(p[1-axis] + t * v[1-axis]) <= half[1-axis] + EPS:
			earliest = minf(earliest, t)
	for x: float in [-HALF_WIDTH, HALF_WIDTH]:
		for y: float in [-HALF_LENGTH, HALF_LENGTH]:
			var t := circle_entry(p - Vector2(x, y), v, radius)
			if t >= 0:
				earliest = minf(earliest, t)
	return earliest if earliest <= 1 else -1.0


static func shot_polygon(center: Vector2, forward: Vector2) -> PackedVector2Array:
	var front := forward * HALF_LENGTH
	var side := forward.orthogonal() * HALF_WIDTH
	return PackedVector2Array([center + front + side, center + front - side,
		center - front - side, center - front + side])


static func projection(poly: PackedVector2Array, axis: Vector2) -> Vector2:
	var lo := poly[0].dot(axis)
	var hi := lo
	for i in range(1, poly.size()):
		var v := poly[i].dot(axis)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	return Vector2(lo, hi)


# A common point of the two closed footprints at the computed TOI. Floating
# point tolerances can leave a microscopic gap; its midpoint is the witness.
static func witness(a: PackedVector2Array, b: PackedVector2Array) -> Vector2:
	var best := INF
	var closest := Vector2.ZERO
	for pass_index in 2:
		var source := a if pass_index == 0 else b
		var target := b if pass_index == 0 else a
		for i in source.size():
			var start := source[i]
			var end := source[(i+1) % source.size()]
			if Geometry2D.is_point_in_polygon(start, target):
				return start
			for j in target.size():
				var c := target[j]
				var d := target[(j+1) % target.size()]
				var hit = Geometry2D.segment_intersects_segment(start, end, c, d)
				if hit != null:
					return hit
				var point := Geometry2D.get_closest_point_to_segment(start, c, d)
				var distance := point.distance_squared_to(start)
				if distance < best:
					best = distance
					closest = (start + point) * 0.5
	return closest


static func axes(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for poly: PackedVector2Array in [a, b]:
		for i in poly.size():
			var edge := poly[(i+1) % poly.size()] - poly[i]
			if edge.length_squared() > EPS * EPS:
				result.append(edge.orthogonal().normalized())
	return result


static func sweep(a: PackedVector2Array, delta: Vector2, b: PackedVector2Array) -> float:
	var enter := 0.0
	var leave := 1.0
	for axis in axes(a, b):
		var pa := projection(a, axis)
		var pb := projection(b, axis)
		var v := delta.dot(axis)
		if absf(v) <= EPS:
			if pa.x > pb.y + EPS or pa.y < pb.x - EPS:
				return -1.0
			continue
		var t0 := (pb.x - pa.y) / v
		var t1 := (pb.y - pa.x) / v
		enter = maxf(enter, minf(t0, t1))
		leave = minf(leave, maxf(t0, t1))
		if enter > leave + 0.0000001:
			return -1.0
	return clampf(enter, 0, 1)


static func wall_shapes(room: Node3D) -> Array:
	var walls := []
	for barrier in ["WallBarrier", "GateBarrier"]:
		var body := room.get_node_or_null(NodePath(barrier))
		if not body:
			continue
		for shape: CollisionShape3D in body.get_children():
			if shape.disabled:
				continue
			var half := (shape.shape as BoxShape3D).size * 0.5
			var poly := PackedVector2Array()
			for corner: Vector2 in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
				var world := shape.to_global(Vector3(corner.x * half.x, 0, corner.y * half.z))
				poly.append(Vector2(world.x, world.z))
			walls.append({"id": barrier + "/" + str(shape.name), "polygon": poly,
				"bounds": Rect2(poly[0], Vector2.ZERO).expand(poly[1]).expand(poly[2]).expand(poly[3])})
	return walls


static func wall_entry(center: Vector2, delta: Vector2, forward: Vector2,
		wall: Dictionary, kind: String) -> float:
	var poly: PackedVector2Array = wall.polygon
	if wall.has("bounds"):
		var travelled := Rect2(center, Vector2.ZERO).expand(center + delta).grow(ORB_RADIUS + EPS)
		if not travelled.intersects(wall.bounds, true):
			return -1.0
	if kind.to_lower() == "player":
		return sweep(shot_polygon(center, forward), delta, poly)
	if Geometry2D.is_point_in_polygon(center, poly):
		return 0.0
	var earliest := 2.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i+1) % poly.size()]
		var edge := b - a
		var length := edge.length()
		var along := edge / length
		var normal := along.orthogonal()
		var offset := center - a
		var depth := offset.dot(normal)
		var span := offset.dot(along)
		if absf(depth) <= ORB_RADIUS + EPS and span >= 0 and span <= length:
			return 0.0
		var normal_speed := delta.dot(normal)
		if normal_speed != 0.0:
			var t := (-signf(normal_speed) * ORB_RADIUS - depth) / normal_speed
			var at := span + delta.dot(along) * t
			if t >= 0 and t <= 1 and at >= 0 and at <= length:
				earliest = minf(earliest, t)
		var corner_time := circle_entry(center - a, delta, ORB_RADIUS)
		if corner_time >= 0:
			earliest = minf(earliest, corner_time)
	return earliest if earliest <= 1 else -1.0
