extends RefCounted

# Polygons are drawn in deck coordinates (x, z). Faces have deliberate flat normals.
static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.length_squared() < 0.01:
		return
	if normal.dot(outward) < 0:
		normal = -normal
	else:
		var swap := b
		b = c
		c = swap
	for p in [a, b, c]:
		tool.set_normal(normal)
		tool.set_uv(Vector2(p.x + 0.5, p.z + 0.5))
		tool.add_vertex(p)


static func _point(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


# A narrow real chamfer on the upper edge catches the inherited studio key.
static func plate(poly: PackedVector2Array, height: float, chamfer: float = 0.012) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector2.ZERO
	for p in poly:
		center += p
	center /= float(poly.size())
	var rim := PackedVector2Array()
	for p in poly:
		rim.append(p.move_toward(center, chamfer))
	var bevel_y := minf(chamfer, height * 0.30)
	for i in poly.size():
		var j := (i + 1) % poly.size()
		var low_a := _point(poly[i], 0)
		var low_b := _point(poly[j], 0)
		var wall_a := _point(poly[i], height - bevel_y)
		var wall_b := _point(poly[j], height - bevel_y)
		var top_a := _point(rim[i], height)
		var top_b := _point(rim[j], height)
		var out := _point((poly[i] + poly[j]) * 0.5 - center, 0).normalized()
		_triangle(tool, low_a, low_b, wall_b, out)
		_triangle(tool, low_a, wall_b, wall_a, out)
		if chamfer > 0.0:
			_triangle(tool, wall_a, wall_b, top_b, out + Vector3.UP)
			_triangle(tool, wall_a, top_b, top_a, out + Vector3.UP)
	for i in range(1, poly.size() - 1):
		_triangle(tool, _point(rim[0], height), _point(rim[i], height), _point(rim[i+1], height), Vector3.UP)
		_triangle(tool, _point(poly[0], 0), _point(poly[i], 0), _point(poly[i+1], 0), Vector3.DOWN)
	return tool.commit()


static func rectangle(w: float, d: float, corner: float) -> PackedVector2Array:
	var x := w * 0.5
	var z := d * 0.5
	var c := minf(corner, minf(x,z) * 0.65)
	return PackedVector2Array([Vector2(-x+c,-z),Vector2(x-c,-z),Vector2(x,-z+c),Vector2(x,z-c),
			Vector2(x-c,z),Vector2(-x+c,z),Vector2(-x,z-c),Vector2(-x,-z+c)])


static func crystal(radius: float, top: float, bottom: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 4:
		var angle := (side + 0.14) * PI * 0.5
		var a := Vector3(cos(angle)*radius, 0, sin(angle)*radius)
		angle += PI * 0.5
		var b := Vector3(cos(angle)*radius, 0, sin(angle)*radius)
		_triangle(tool, a, b, Vector3.UP*top, (a+b).normalized()+Vector3.UP)
		_triangle(tool, b, a, Vector3.DOWN*bottom, (a+b).normalized()+Vector3.DOWN)
	return tool.commit()

