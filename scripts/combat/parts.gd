extends RefCounted

const Geo := preload("res://scripts/combat/geometry.gd")
const NAMES := {"black": "BlockBody", "white": "PyramidFront"}
# Distance tolerance for moving/turning convex pieces, in world units.
const SKIN := 0.000002


# The N04-S root moves on XZ and only turns about Y; height is relative to
# its ground root. Mesh-to-root transforms include the complete GLB hierarchy.
static func read_parts(model: Node3D, shot_height: float = 0.58) -> Dictionary:
	var result := {}
	for key: String in NAMES:
		var part := model.find_child(NAMES[key], true, false) as MeshInstance3D
		if not part:
			push_error("Missing N04-S mesh " + NAMES[key])
			return {}
		var xform := Transform3D.IDENTITY
		var node: Node3D = part
		while node != model:
			xform = node.transform * xform
			node = node.get_parent_node_3d()
		var vertices := part.mesh.get_faces()
		var section := PackedVector2Array()
		for i in range(0, vertices.size(), 3):
			for j in 3:
				var a := xform * vertices[i + j]
				var b := xform * vertices[i + (j+1) % 3]
				if absf(a.y - shot_height) < Geo.EPS:
					section.append(Vector2(a.x, a.z))
				if (a.y - shot_height) * (b.y - shot_height) < 0.0:
					var at := a.lerp(b, (shot_height-a.y) / (b.y-a.y))
					section.append(Vector2(at.x, at.z))
		if section.size() < 3:
			continue
		var hull := Geometry2D.convex_hull(section)
		hull.resize(hull.size()-1) # Godot repeats the first vertex.
		# Triangulated coplanar faces may contribute almost-collinear points.
		var corners := PackedVector2Array()
		for i in hull.size():
			var prev := hull[i] - hull[(i+hull.size()-1) % hull.size()]
			var next := hull[(i+1) % hull.size()] - hull[i]
			if absf(prev.normalized().cross(next.normalized())) > 0.00001:
				corners.append(hull[i])
		if corners.size() >= 3:
			result[key] = corners
	return result


static func world_poly(poly: PackedVector2Array, pose: Transform3D) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in poly:
		var world := pose * Vector3(p.x, 0, p.y)
		result.append(Vector2(world.x, world.z))
	return result


static func contacts(parts: Dictionary, from_pose: Transform3D, to_pose: Transform3D,
		center: Vector2, delta: Vector2, forward: Vector2) -> Array:
	var result := []
	var shot := Geo.shot_polygon(center, forward)
	var move := to_pose.origin - from_pose.origin
	var relative := delta - Vector2(move.x, move.z)
	var angle := from_pose.basis.get_rotation_quaternion().angle_to(to_pose.basis.get_rotation_quaternion())
	var rotating := not from_pose.basis.is_equal_approx(to_pose.basis)
	for key: String in parts:
		var poly: PackedVector2Array = parts[key]
		var t: float
		if not rotating:
			t = Geo.sweep(shot, relative, world_poly(poly, from_pose))
		else:
			var radius := 0.0
			for p in poly:
				radius = maxf(radius, p.length())
			# Quaternion.angle_to can round tiny angles to zero. Use signed XZ
			# yaw via atan2 as a second bound on the rigid path speed.
			var x0 := Vector2(from_pose.basis.x.x, from_pose.basis.x.z)
			var x1 := Vector2(to_pose.basis.x.x, to_pose.basis.x.z)
			angle = maxf(angle, absf(x0.angle_to(x1)))
			var speed_bound := relative.length() + angle * radius
			var context := {"poly":poly, "from":from_pose, "to":to_pose,
				"center":center, "delta":delta, "forward":forward, "bound":speed_bound}
			t = 0.0 if _gap(context, 0.0) <= SKIN else _first_rotation(context, 0.0, 1.0)
		if t >= 0:
			var inside := false
			var edge := false
			if t == 0.0:
				var shape := world_poly(poly, from_pose)
				for i in shape.size():
					var p := Geometry2D.get_closest_point_to_segment(center, shape[i], shape[(i+1) % shape.size()])
					if center.distance_to(p) <= SKIN:
						edge = true
						break
				inside = not edge and Geometry2D.is_point_in_polygon(center, shape)
			result.append({"part":key, "t":t, "initial":t == 0.0,
				"center_inside":inside, "center_on_edge":edge})
	return result


static func _gap(ctx: Dictionary, fraction: float) -> float:
	var from_pose: Transform3D = ctx.from
	var pose := from_pose.interpolate_with(ctx.to, fraction)
	var a := Geo.shot_polygon(ctx.center + ctx.delta * fraction, ctx.forward)
	var b := world_poly(ctx.poly, pose)
	var gap := -INF
	for axis in Geo.axes(a, b):
		var p := Geo.projection(a, axis)
		var q := Geo.projection(b, axis)
		gap = maxf(gap, maxf(p.x - q.y, q.x - p.y))
	return gap


static func _first_rotation(ctx: Dictionary, lo: float, hi: float) -> float:
	# A fixed separating axis at the midpoint bounds all times in this
	# interval by relative translation + maximum swept vertex arc. Prune
	# only proven disjoint intervals; always inspect the earlier half first.
	var mid := (lo + hi) * 0.5
	var excursion: float = ctx.bound * (hi - lo) * 0.5
	var gap := _gap(ctx, mid)
	if gap > excursion + SKIN:
		return -1.0
	if excursion <= SKIN or hi-lo < 0.000000001:
		return mid
	var early := _first_rotation(ctx, lo, mid)
	return early if early >= 0.0 else _first_rotation(ctx, mid, hi)
