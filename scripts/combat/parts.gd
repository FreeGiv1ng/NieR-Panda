extends RefCounted

const G := preload("res://scripts/combat/geometry.gd")
const NAMES := {"black": "BlockBody", "white": "PyramidFront"}
# Spatial tolerance for a closed surface in float32 model coordinates.
const SKIN := 0.00000035
const BODY_HALF_SIDE := G.HALF_WIDTH / sqrt(2.0)


# Both pieces of the P2-C mesh are closed and convex. Retain their complete
# triangles in root-local coordinates. The horizontal section is diagnostic.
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
		var faces := xform * part.mesh.get_faces()
		result[key] = _convex_piece(faces, shot_height)
	return result


static func _convex_piece(faces: PackedVector3Array, height: float) -> Dictionary:
	var vertices := PackedVector3Array()
	for p in faces:
		if not vertices.has(p):
			vertices.append(p)
	var centroid := Vector3.ZERO
	var radius := 0.0
	for p in vertices:
		centroid += p
		radius = maxf(radius, Vector2(p.x, p.z).length())
	centroid /= vertices.size()
	var planes: Array[Plane] = []
	var directions := PackedVector3Array()
	var edges: Array[PackedVector3Array] = []
	var section_points := PackedVector2Array()
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var normal := (faces[i+1]-a).cross(faces[i+2]-a).normalized()
		if normal.dot(centroid-a) > 0:
			normal = -normal
		var plane := Plane(normal, a)
		if not planes.any(func(existing: Plane): return existing.is_equal_approx(plane)):
			planes.append(plane)
		for j in 3:
			a = faces[i+j]
			var b := faces[i+(j+1)%3]
			if a > b:
				var swap := a
				a = b
				b = swap
			var edge := PackedVector3Array([a,b])
			if edges.has(edge):
				continue
			edges.append(edge)
			_add_axis(directions, (b-a).normalized())
			if absf(a.y-height) < SKIN:
				section_points.append(Vector2(a.x,a.z))
			if absf(b.y-height) < SKIN:
				section_points.append(Vector2(b.x,b.z))
			if (a.y-height)*(b.y-height) < 0.0:
				var at := a.lerp(b, (height-a.y)/(b.y-a.y))
				section_points.append(Vector2(at.x,at.z))
	var corners := PackedVector2Array()
	if section_points.size() >= 3:
		var hull := Geometry2D.convex_hull(section_points)
		hull.resize(hull.size()-1)
		for i in hull.size():
			var prev := hull[i] - hull[(i+hull.size()-1) % hull.size()]
			var next := hull[(i+1) % hull.size()] - hull[i]
			if absf(prev.normalized().cross(next.normalized())) > 0.00001:
				corners.append(hull[i])
	return {"vertices":vertices, "edges":edges, "directions":directions,
		"planes":planes, "radius":radius, "section":corners}


static func world_poly(poly: PackedVector2Array, pose: Transform3D) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in poly:
		var world := pose * Vector3(p.x, 0, p.y)
		result.append(Vector2(world.x, world.z))
	return result


# A white shot is a 45-degree rolled box, including the narrow bottom ridge.
# Work relative to the part to keep projection precision independent of room size.
static func _box_axes(forward: Vector3) -> PackedVector3Array:
	var side := forward.cross(Vector3.UP)
	return PackedVector3Array([forward, (side+Vector3.UP).normalized(), (side-Vector3.UP).normalized()])


static func _add_axis(axes: PackedVector3Array, axis: Vector3) -> void:
	for other in axes:
		if (other-axis).length_squared() < 1e-13 or (other+axis).length_squared() < 1e-13:
			return
	axes.append(axis)


# Checks face normals of both solids and every edge/edge cross product.
# Parallel motion intersects the time intervals on all separating axes exactly.
# With no motion, return the largest signed gap for rigid rotation subdivision.
static func _sat(piece: Dictionary, point: Vector3, box: PackedVector3Array, motion: Vector3,
		distance_only: bool, gap_limit: float = INF) -> float:
	var axes := box.duplicate()
	for plane: Plane in piece.planes:
		axes.append(plane.normal)
	var face_count := axes.size()
	var enter := 0.0
	var leave := 1.0
	var gap := -INF
	var index := 0
	while index < axes.size():
		var axis := axes[index]
		index += 1
		if index == face_count:
			# Generate edge cross products only if earlier face axes did not
			# already prove the swept interval disjoint.
			for edge: Vector3 in piece.directions:
				for side in box:
					var cross := edge.cross(side)
					if cross.length_squared() > 1e-14:
						axes.append(cross.normalized())
		var lo := INF
		var hi := -INF
		for vertex: Vector3 in piece.vertices:
			var value := axis.dot(vertex)
			lo = minf(lo, value)
			hi = maxf(hi, value)
		var projection := point.dot(axis)
		var extent := G.HALF_LENGTH*absf(box[0].dot(axis)) + BODY_HALF_SIDE*(absf(box[1].dot(axis))+absf(box[2].dot(axis)))
		var lower := lo - projection - extent
		var upper := hi - projection + extent
		if distance_only:
			gap = maxf(gap, maxf(lower, -upper))
			if gap > gap_limit:
				return gap
			continue
		var speed := motion.dot(axis)
		if absf(speed) < 1e-12:
			if lower > SKIN or upper < -SKIN:
				return -1.0
			continue
		var t0 := lower/speed
		var t1 := upper/speed
		enter = maxf(enter,minf(t0,t1))
		leave = minf(leave,maxf(t0,t1))
		if enter > leave + 1e-8:
			return -1.0
	return gap if distance_only else clampf(enter,0,1)


static func contacts(parts: Dictionary, from_pose: Transform3D, to_pose: Transform3D,
		center: Vector2, delta: Vector2, forward: Vector2, shot_height: float = 0.58) -> Array:
	var result := []
	var start := Vector3(center.x,shot_height,center.y)
	var travel := Vector3(delta.x,0,delta.y)
	var facing := Vector3(forward.x,0,forward.y)
	var relative := travel - (to_pose.origin - from_pose.origin)
	var yaw := absf(from_pose.basis.z.signed_angle_to(to_pose.basis.z, Vector3.UP))
	var start_xz := center - Vector2(from_pose.origin.x,from_pose.origin.z)
	var travel_xz := Vector2(relative.x,relative.z)
	var closest := start_xz
	if travel_xz.length_squared() > 0:
		closest += travel_xz * clampf(-start_xz.dot(travel_xz)/travel_xz.length_squared(),0,1)
	for key: String in parts:
		var piece: Dictionary = parts[key]
		# Rigid yaw preserves the circumscribed horizontal radius.
		if closest.length() > piece.radius + Vector2(G.HALF_LENGTH,G.HALF_WIDTH).length() + 4*SKIN:
			continue
		var t: float
		if yaw == 0.0:
			var inverse := from_pose.basis.transposed()
			t = _sat(piece, inverse*(start-from_pose.origin), _box_axes(inverse*facing), inverse*relative, false)
		else:
			var ctx := {"piece":piece,"from":from_pose,"to":to_pose,"start":start,"travel":travel,
				"facing":facing,"bound":relative.length()+yaw*piece.radius}
			t = 0.0 if _gap(ctx,0,SKIN) <= SKIN else _first_rotation(ctx,0,1)
		if t < 0:
			continue
		var pose := from_pose.interpolate_with(to_pose,t)
		var point := pose.affine_inverse()*(start+t*travel)
		var box := _box_axes(pose.basis.transposed()*facing)
		var center_gap := -INF
		for face: Plane in piece.planes:
			center_gap = maxf(center_gap,face.distance_to(point))
		result.append({"part":key,"t":t,"initial":t==0.0,
			"center_inside":t==0.0 and center_gap < -SKIN,"center_on_edge":t==0.0 and absf(center_gap)<=SKIN,
			"witness":pose*_witness(piece,point,box)})
	return result


static func _gap(ctx: Dictionary, t: float, limit: float) -> float:
	var from: Transform3D = ctx.from
	var pose := from.interpolate_with(ctx.to,t)
	var inv := pose.basis.transposed()
	return _sat(ctx.piece,inv*(ctx.start+ctx.travel*t-pose.origin),_box_axes(inv*ctx.facing),Vector3.ZERO,true,limit)


static func _first_rotation(ctx: Dictionary, lo: float, hi: float) -> float:
	var mid := (lo+hi)*0.5
	var excursion: float = ctx.bound*(hi-lo)*0.5
	var gap := _gap(ctx,mid,excursion+SKIN)
	# The separating plane at the midpoint cannot close faster than the two
	# bodies' relative translation plus the maximum rotating vertex arc.
	if gap > excursion + SKIN:
		return -1.0
	if excursion <= SKIN or hi-lo < 1e-10:
		return mid
	var early := _first_rotation(ctx,lo,mid)
	return early if early >= 0 else _first_rotation(ctx,mid,hi)


static func _clip_edge(a: Vector3, b: Vector3, planes: Array[Plane]) -> Variant:
	var enter := 0.0
	var leave := 1.0
	for plane in planes:
		# Include the bounded rotating-query and single precision contact skin.
		var da := plane.distance_to(a) - SKIN*6
		var db := plane.distance_to(b) - SKIN*6
		if minf(da,db) > 0:
			return null
		if da*db < 0:
			var t := da/(da-db)
			if da > db:
				enter = maxf(enter,t)
			else:
				leave = minf(leave,t)
	if enter > leave:
		return null
	return a.lerp(b, (enter+leave)*0.5)


# An intersection vertex lies on an edge of one solid and inside the other.
# Clip in both directions to cover edge-face contact and containment.
static func _witness(piece: Dictionary, point: Vector3, box: PackedVector3Array) -> Vector3:
	var half := PackedFloat32Array([G.HALF_LENGTH,BODY_HALF_SIDE,BODY_HALF_SIDE])
	var planes: Array[Plane] = []
	for i in 3:
		for sign_value: float in [-1.0,1.0]:
			var normal := box[i]*sign_value
			planes.append(Plane(normal,point+normal*half[i]))
	for edge: PackedVector3Array in piece.edges:
		var hit = _clip_edge(edge[0],edge[1],planes)
		if hit != null:
			return hit
	for i in 3:
		var j := (i+1)%3
		var k := (i+2)%3
		for sj: float in [-1.0,1.0]:
			for sk: float in [-1.0,1.0]:
				var middle := point+box[j]*half[j]*sj+box[k]*half[k]*sk
				var hit = _clip_edge(middle-box[i]*half[i],middle+box[i]*half[i],piece.planes)
				if hit != null:
					return hit
	push_error("N04-S contact witness outside both convex bodies")
	return Vector3.INF
