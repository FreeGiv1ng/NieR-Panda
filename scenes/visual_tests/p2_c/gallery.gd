extends Node3D

enum View { COMBINED, CLEANER, FAMILIES, ROUNDS, MOTION }

const CLEANER := preload("res://assets/models/p2_c/cleaner.tscn")
const BLOCK := preload("res://assets/models/p2_c/block_black.tscn")
const SHIELD := preload("res://assets/models/p2_c/block_shield.tscn")
const CYLINDER := preload("res://assets/models/p2_c/cylinder.tscn")
const SPHERE := preload("res://assets/models/p2_c/sphere.tscn")
const PLAYER := preload("res://assets/projectiles/p2_c/player.tscn")
const Y_ROUND := preload("res://assets/projectiles/p2_c/y.tscn")
const N_ROUND := preload("res://assets/projectiles/p2_c/n.tscn")
const NAMES := ["综合", "CLEANER", "敌人模型族", "三类弹丸", "直线运动"]
const FLIGHT_Y := 0.58

var view := View.COMBINED
var models: Array[Node3D] = []
var rounds: Array[Node3D] = []
var references: MeshInstance3D
var elapsed := 0.0
var playing := false


func _ready() -> void:
	# P2-B 先完成窗口与 HUD 初始化，再显示本批标题。
	select_view.call_deferred(View.COMBINED)


func _title() -> void:
	get_window().title = "NieR:Panda | P2-C · %s   [1–5 展示  6 近墙  R 旋转  V 参考圈  空格 暂停]" % NAMES[view]


func handle_key(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_5:
		select_view(event.keycode - KEY_1)
		return
	match event.keycode:
		KEY_6:
			get_tree().change_scene_to_file.call_deferred("res://scenes/visual_tests/p2_c/wall.tscn")
		KEY_R:
			for model in models:
				model.rotate_y(PI / 4)
		KEY_V:
			if is_instance_valid(references):
				references.visible = not references.visible
		KEY_SPACE:
			if view == View.MOTION:
				playing = not playing


func select_view(next: int) -> void:
	view = next
	models.clear()
	rounds.clear()
	references = null
	for child in get_children():
		remove_child(child)
		child.queue_free()
	playing = view == View.MOTION
	elapsed = 0.0
	match view:
		View.COMBINED:
			_model(CLEANER, -2, 3, -28)
			_model(BLOCK, -4, -3, 155)
			_model(SHIELD, 2.2, -1.8, 135)
			_model(CYLINDER, 5, 1, 0)
			_model(SPHERE, 0, -5, 0)
			for i in 3:
				_round(PLAYER, -1.4 + 0.48 * i, 1.85 - 0.90 * i, -28)
				_round(Y_ROUND, -3.6 + 0.25 * i, -1.9 + i, 0)
				_round(N_ROUND, 3.7 - i, 1.42 + 0.33 * i, 0)
		View.CLEANER:
			var craft := _model(CLEANER, 0, 0, 0)
			references = _reference_rings()
			craft.add_child(references)
		View.FAMILIES:
			for row in 4:
				# 从远到近展示正面、侧面、斜面及背面，四列对应两种组合体、圆柱、球。
				var z := -4.5 + 3.0 * row
				var yaw: float = [180.0, 90.0, 55.0, 0.0][row]
				_model(BLOCK, -4.5, z, yaw)
				_model(SHIELD, -1.5, z, yaw)
				_model(CYLINDER, 1.5, z, yaw)
				_model(SPHERE, 4.5, z, yaw)
		View.ROUNDS:
			for col in 3:
				var x := -2.5 + 2.5 * col
				var asset: PackedScene = [PLAYER, Y_ROUND, N_ROUND][col]
				for row in 3:
					_round(asset, x, -2.0 + row * 2, row * 45)
		View.MOTION:
			for asset in [PLAYER, Y_ROUND, N_ROUND]:
				_round(asset, 0, 0, -90)
			set_motion_time(0.0)
	_title()


func _model(asset: PackedScene, x: float, z: float, yaw: float) -> Node3D:
	var instance := asset.instantiate() as Node3D
	add_child(instance)
	instance.position = Vector3(x, 0, z)
	instance.rotation_degrees.y = yaw
	models.append(instance)
	return instance


func _round(asset: PackedScene, x: float, z: float, yaw: float) -> void:
	var instance := asset.instantiate() as Node3D
	add_child(instance)
	instance.position = Vector3(x, FLIGHT_Y, z)
	instance.rotation_degrees.y = yaw
	rounds.append(instance)


func _process(delta: float) -> void:
	if playing:
		set_motion_time(elapsed + delta)


func set_motion_time(seconds: float) -> void:
	elapsed = seconds
	# 两种敌弹同速并排，中心间距 0.90 格。三条轨迹均沿 +X，越过终点回到起点。
	var speeds := [16.0, 5.0, 5.0]
	var lanes := [-1.5, 0.0, 0.9]
	for i in rounds.size():
		rounds[i].position = Vector3(-8.0 + fposmod(seconds * speeds[i], 16), FLIGHT_Y, lanes[i])


func _reference_rings() -> MeshInstance3D:
	# 三组历史圆仅供 V 键对照，不参与物理。
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	var radii := [0.30, 0.43, 1.10]
	var colors := [Color("#963a36"), Color("#31596e"), Color("#397459")]
	for i in radii.size():
		mesh.surface_set_color(colors[i])
		for step in 72:
			for endpoint in [step, step + 1]:
				var angle: float = TAU * endpoint / 72.0
				mesh.surface_add_vertex(Vector3(cos(angle), 0, sin(angle)) * radii[i])
	mesh.surface_end()
	var instance := MeshInstance3D.new()
	instance.name = "PrototypeReferences"
	instance.mesh = mesh
	instance.position.y = 0.012
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visible = false
	return instance
