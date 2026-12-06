extends Node3D

const GROUND := preload("res://assets/infection/ground.tres")
const CHIP := preload("res://assets/effects/p2_d/chip.tres")
const CHIP_BUDGET := 8
const CHIP_DECAY := 0.16
const FLOOR_OFFSET := 0.006 # Depth separation from the intact P2-B floor, no collision.
const CORNERS := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5),
		Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]

var tiles := MeshInstance3D.new()
var anchor := Node3D.new()
var fragments := MultiMeshInstance3D.new()
var anchor_infected := true
var source := false
var kind := 0
var current_cells: Array = []
var _template: Array = []
var _chip_cells: Array[Vector2i] = []
var _chip_decay_start := {}
var _clock := 0.0
var _light := MeshInstance3D.new()
var _crest := MeshInstance3D.new()
var _wave := MeshInstance3D.new()
var _lit := _matte(Color("#e5d6a7"), 0.18)
var _live_rail := _matte(Color("#aca48c"))
var _spent := _matte(Color("#817f79"))


func _init() -> void:
	tiles.name = "InfectedTiles"
	tiles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tiles.material_override = GROUND
	add_child(tiles)
	anchor.name = "Anchor"
	add_child(anchor)
	fragments.name = "PollutionFragments"
	fragments.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fragments)
	_build_anchor()


func configure(infection_kind: int, cells: Array, is_source: bool = false) -> void:
	kind = infection_kind
	source = is_source
	_template = cells.duplicate()
	tiles.set_instance_shader_parameter("infection_kind", kind)
	_crest.visible = source
	anchor.scale = Vector3.ONE * (1.19 if source else 1.0)
	_configure_chips()
	current_cells = []
	tiles.mesh = null
	_clock = 0.0
	_chip_decay_start.clear()
	set_state(_template, true)


func set_state(remaining: Array, infected: bool) -> void:
	anchor_infected = infected
	_light.material_override = _lit if infected else _spent
	_crest.material_override = _live_rail if infected else _spent
	_wave.visible = source and infected
	if remaining != current_cells:
		for coord in _chip_cells:
			if coord in remaining:
				_chip_decay_start.erase(coord)
			elif coord in current_cells:
				_chip_decay_start[coord] = _clock
		current_cells = remaining.duplicate()
		tiles.mesh = _make_tiles(remaining)
	sample(_clock, fragments.visible)


func _make_tiles(cells: Array) -> ArrayMesh:
	if cells.is_empty():
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var triangles := PackedInt32Array()
	for coord: Vector2i in cells:
		var first := vertices.size()
		for corner: Vector2 in CORNERS:
			vertices.append(Vector3(coord.x + corner.x, FLOOR_OFFSET, coord.y + corner.y))
			normals.append(Vector3.UP)
			uvs.append(corner + Vector2(0.5, 0.5))
		for index: int in [0, 1, 2, 0, 2, 3]:
			triangles.append(first + index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Read submitted geometry; the diagnostic does not echo the requested cells.
func rendered_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if tiles.mesh != null:
		var vertices: PackedVector3Array = tiles.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, vertices.size(), 4):
			var center := (vertices[i] + vertices[i + 2]) * 0.5
			result.append(Vector2i(roundi(center.x), roundi(center.z)))
	return result


func reset_visuals() -> void:
	_chip_decay_start.clear()
	_clock = 0.0
	set_state(_template, true)


func _configure_chips() -> void:
	_chip_cells.clear()
	# A stable stratified subset of the ORIGINAL template. Clearing a cell
	# never relocates its fragment onto a neighboring tile or the anchor.
	var candidates := _template.duplicate()
	candidates.erase(Vector2i.ZERO)
	var budget := mini(CHIP_BUDGET, ceili(candidates.size() / 4.0))
	for i in budget:
		_chip_cells.append(candidates[floori((i + 0.5) * candidates.size() / budget)])
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = CHIP
	batch.instance_count = budget
	batch.visible_instance_count = 0
	fragments.multimesh = batch


func sample(seconds: float, particles_enabled: bool = true) -> void:
	if seconds < _clock:
		_chip_decay_start.clear()
	_clock = seconds
	fragments.visible = particles_enabled
	if _wave.visible:
		var phase := fposmod(seconds, 1.8) / 1.8
		_wave.scale = Vector3.ONE * lerpf(1.0, 1.42, phase)
		# The separate, shallow outer echo fades before returning to its seat.
		var mat := _wave.material_override as StandardMaterial3D
		mat.albedo_color = Color(0.69, 0.65, 0.53, 0.72 * (1.0 - smoothstep(0.42, 1.0, phase)))
	var batch := fragments.multimesh
	var count := 0
	for i in _chip_cells.size():
		var coord := _chip_cells[i]
		var scale_factor := 1.0
		if coord not in current_cells:
			if not _chip_decay_start.has(coord):
				continue
			scale_factor = 1.0 - smoothstep(0.0, CHIP_DECAY, seconds - float(_chip_decay_start[coord]))
			if scale_factor <= 0.001:
				_chip_decay_start.erase(coord)
				continue
		if not particles_enabled:
			continue
		var angle := i * 2.39996 + kind + coord.x * 0.8
		var local_at := Vector3(coord.x + cos(angle) * 0.26,
				0.18 + 0.06 * sin(seconds * 2.0 + angle), coord.y + sin(angle) * 0.26)
		var orientation := Basis(Vector3.UP, angle + 0.32 * seconds) * Basis(Vector3.RIGHT, 0.48)
		var size := Vector3(0.15, 0.075, 0.10) * scale_factor
		batch.set_instance_transform(count, Transform3D(orientation.scaled_local(size), local_at))
		var color := Color("#94938c") if i % 3 == 0 else Color("#494a49")
		batch.set_instance_color(count, color.srgb_to_linear())
		count += 1
	batch.visible_instance_count = count


func _build_anchor() -> void:
	var base := MeshInstance3D.new()
	base.name = "GraphiteBezel"
	base.mesh = _diamond_ring(0.47, 0.34, 0.016, 0.071)
	base.material_override = _matte(Color("#393b3a"))
	anchor.add_child(base)
	var rail := MeshInstance3D.new()
	rail.name = "InsetRim"
	rail.mesh = _diamond_ring(0.433, 0.383, 0.071, 0.082)
	rail.material_override = _live_rail
	anchor.add_child(rail)
	_light.name = "Center"
	var dot := CylinderMesh.new()
	dot.radial_segments = 4
	dot.rings = 0
	dot.bottom_radius = 0.13
	dot.top_radius = 0.094
	dot.height = 0.07
	_light.mesh = dot
	_light.position.y = 0.049
	anchor.add_child(_light)
	_crest.name = "SourceOuterRim"
	_crest.mesh = _diamond_ring(0.65, 0.585, 0.017, 0.051)
	anchor.add_child(_crest)
	_wave.name = "SourcePulse"
	_wave.mesh = _diamond_ring(0.695, 0.663, 0.015, 0.025)
	var echo := _matte(Color("#aaa38b"))
	echo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wave.material_override = echo
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anchor.add_child(_wave)


func _diamond_ring(outer_radius: float, inner_radius: float, bottom: float, top: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]
	for i in 4:
		var u: Vector3 = points[i]
		var v: Vector3 = points[(i + 1) % 4]
		var high := Vector3.UP * top
		var low := Vector3.UP * bottom
		var outer_a := u * outer_radius
		var outer_b := v * outer_radius
		var inner_a := u * inner_radius
		var inner_b := v * inner_radius
		_quad(st, outer_a * 0.98 + high, outer_b * 0.98 + high, inner_b + high, inner_a + high)
		_quad(st, outer_a + low, outer_b + low, outer_b * 0.98 + high, outer_a * 0.98 + high)
		_quad(st, inner_b + low, inner_a + low, inner_a + high, inner_b + high)
	return st.commit()


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for vertex: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(normal)
		st.add_vertex(vertex)


func _matte(color: Color, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.84
	material.metallic_specular = 0.18
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material
