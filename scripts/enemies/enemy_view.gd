extends Node3D

const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const GRID := preload("res://assets/boss/protection_grid.gdshader")
var model: Node3D
var _meshes: Array[Node] = []
var _materials: Array[Material] = []
var _white := StandardMaterial3D.new()
var _hit := StandardMaterial3D.new()
var _blocked := StandardMaterial3D.new()
var _grid: MeshInstance3D
var _link: Fragments
var _death: Fragments
var _impact: Fragments
var _hit_point := Vector3.ZERO
var _hit_until := -INF
var _immune_hit := false
var _style := ""
var _seed := 0
var _radius := 0.0


func setup(scene: PackedScene, key: String, radius: float) -> void:
	_seed = key.hash()
	_radius = radius
	model = scene.instantiate()
	add_child(model)
	_meshes = model.find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in _meshes:
		_materials.append(mesh.material_override)
	_white.albedo_color = Color("#e6e6df")
	_hit.albedo_color = Color("#a6a3a1")
	_blocked.albedo_color = Color("#b8c8cd")


func hit(at: float, blocked: bool, point: Vector3) -> void:
	_hit_point = point
	if blocked and _impact == null:
		_impact = Fragments.new()
		add_child(_impact)
		_impact.configure(&"dissolve", 6, Color("#93acba"), Color("#d8e5e7"), 0.09, 0.33, _seed)
	_hit_until = at + 0.10
	_immune_hit = blocked


func _build_protection() -> void:
	var shell := SphereMesh.new()
	shell.radius = _radius + 0.04
	shell.height = shell.radius * 2.0
	_grid = MeshInstance3D.new()
	_grid.position.y = 0.48
	_grid.mesh = shell
	var material := ShaderMaterial.new()
	material.shader = GRID
	_grid.material_override = material
	_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grid)
	_link = Fragments.new()
	add_child(_link)
	_link.configure(&"transfer", 6, Color("#a0b9c4"), Color("#e5e6dc"), 0.09, 0.22, _seed)


func sample(at: float, death_at: float, protected_now: bool, source: Vector3, born: float) -> void:
	if protected_now and _grid == null:
		_build_protection()
	if _grid != null:
		_grid.visible = protected_now
		if protected_now:
			var progress := fposmod(at - born, 1.2) / 0.85
			_link.sample(progress, source + Vector3.UP * 0.52, global_position + Vector3.UP * 0.40)
		else:
			_link.hide()
	if _impact != null:
		if _immune_hit and at < _hit_until and at < death_at:
			_impact.sample(1.0 - (_hit_until-at) / 0.10, _hit_point, _hit_point)
		else:
			_impact.hide()
	if at >= death_at:
		model.hide()
		if at < death_at + 0.32:
			if _death == null:
				_death = Fragments.new()
				add_child(_death)
				_death.configure(&"dissolve", 14, Color("#303336"), Color("#767b7b"), 0.10, 0.78, _seed)
			var center := global_position + Vector3.UP * 0.36
			_death.sample((at - death_at) / 0.32, center, center)
		elif _death != null:
			_death.hide()
		return
	var style := "protected" if protected_now else "normal"
	if at < _hit_until:
		style = ("protected_block" if protected_now else "blocked") if _immune_hit else "hit"
	if style == _style:
		return
	_style = style
	for i in _meshes.size():
		var mesh: MeshInstance3D = _meshes[i]
		mesh.material_override = _materials[i]
		match style:
			"protected": mesh.material_override = _white
			"hit":
				# Keep the white N04-S front readable through a black-body hit.
				if mesh.name != &"PyramidFront" or _materials[i] == null:
					mesh.material_override = _hit
			"protected_block": mesh.material_override = _blocked
			"blocked":
				if mesh.name == &"PyramidFront" and _materials[i] != null:
					mesh.material_override = _blocked
			_: pass
