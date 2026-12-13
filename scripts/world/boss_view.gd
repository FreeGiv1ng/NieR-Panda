extends Node3D

const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const T := preload("res://scripts/combat/tuning.gd")
const ROOM := preload("res://scripts/world/room_spec.gd")

var model: Node3D
var _transfer := Fragments.new()
var _lanes: Array[MeshInstance3D] = []
var _charging := false
var _tips: Array[StandardMaterial3D] = []
var _charge_levels: Array[float] = []
var _direction := Vector3.ZERO
var _starts: Array = []
var _breakdown: Array[Dictionary] = []
var _data_core: MeshInstance3D


func setup(core: Node3D) -> void:
	model = core
	# Prepare the emissive variant with the model. A zero multiplier keeps
	# each tip dark without compiling a new shader on the first B05 cue.
	for i in 3:
		model.set_tip_charge(i, 1.0)
		var tip: MeshInstance3D = model.find_child("Tip%d" % i, true, false)
		var material: StandardMaterial3D = tip.get_active_material(0)
		_tips.append(material)
		_charge_levels.append(material.emission_energy_multiplier)
		material.emission_energy_multiplier = 0.0
	add_child(_transfer)
	_transfer.configure(&"transfer",12,Color("#65696a"),Color("#8ca7b4"),0.17,0.14,193)
	_transfer.hide()
	for i in 3:
		var lane := MeshInstance3D.new()
		lane.name = "LockedLane%d" % i
		lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.albedo_color = Color("#8845cbc7") if i == 1 else Color("#ed7e24a3")
		lane.material_override = ink
		lane.hide()
		add_child(lane)
		_lanes.append(lane)


func _set_charging(enabled: bool) -> void:
	if enabled == _charging:
		return
	_charging = enabled
	for i in _tips.size():
		_tips[i].emission_energy_multiplier = _charge_levels[i] if enabled else 0.0


func sample(session) -> void:
	var boss = session.boss
	if boss == null:
		return
	var active: bool = session.mission.status == "active"
	var source: Dictionary = session.combat.targets.get("B.protector",{})
	var linked := active and int(source.get("hp",0)) > 0
	var state := 0
	if boss.phase == 2:
		state = (2 if linked else 1) if boss.shielded() else 3
	elif boss.phase == 3:
		state = 4
	if model.visual_state != state:
		model.set_visual_state(state)
	if _breakdown.is_empty():
		model.visible = session.mission.status != "success"
	if linked:
		_transfer.sample(fposmod(session.logic_seconds,0.8)/0.63,
			source.point+Vector3.UP*0.43,model.global_position+Vector3.UP*1.5)
	else:
		_transfer.hide()
	_set_charging(active and boss.scan_charging)
	if not active or boss.scan_origins.is_empty():
		if not _starts.is_empty():
			_starts.clear()
			for lane in _lanes:
				lane.hide()
	elif _starts != boss.scan_origins or _direction != boss.scan_direction:
		_starts = boss.scan_origins.duplicate()
		_direction = boss.scan_direction
		for i in 3:
			_lanes[i].mesh = _lane_mesh(_starts[i],_direction,i == 1)
			_lanes[i].show()


func sample_breakdown(progress: float) -> void:
	if _breakdown.is_empty():
		model.show()
		# Extinguish the incense, leaving the established core shell materials
		# available to the model's existing layer masks.
		_set_charging(false)
		var nucleus := SphereMesh.new()
		nucleus.radius = 0.25
		nucleus.height = 0.50
		nucleus.radial_segments = 8
		nucleus.rings = 4
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color = Color("#ccecd8")
		light.emission_enabled = true
		light.emission = Color("#a9d6bb")
		light.emission_energy_multiplier = 1.6
		_data_core = MeshInstance3D.new()
		_data_core.mesh = nucleus
		_data_core.material_override = light
		_data_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_data_core)
		_data_core.global_position = model.global_position + Vector3.UP * 1.44
		for i in 2:
			var cloud := Fragments.new()
			add_child(cloud)
			cloud.configure(&"dissolve", 33, Color("#343b3b"), Color("#aebdb6"), 0.15, 2.8 + i, 511 + i)
			_breakdown.append({"cloud":cloud, "point":model.global_position + Vector3.UP * (0.9 + 1.5 * i)})
	model.set_layer_dissolve(&"incense", smoothstep(0.04, 0.40, progress))
	model.set_layer_dissolve(&"claws", smoothstep(0.13, 0.52, progress))
	model.set_layer_dissolve(&"mask", smoothstep(0.21, 0.65, progress))
	model.set_layer_dissolve(&"ears", smoothstep(0.31, 0.78, progress))
	model.set_layer_dissolve(&"core", smoothstep(0.43, 0.95, progress))
	var core_size := smoothstep(0.42, 0.68, progress) * (1.0 - smoothstep(0.78, 0.99, progress))
	_data_core.visible = core_size > 0.0
	_data_core.scale = Vector3.ONE * maxf(core_size, 0.001)
	for i in _breakdown.size():
		var entry := _breakdown[i]
		entry.cloud.sample(smoothstep(0.07 + i * 0.15, 1.0, progress), entry.point, entry.point)
	model.visible = progress < 1.0


func _lane_mesh(origin: Vector3, direction: Vector3, doubled: bool) -> ImmediateMesh:
	# Coplanar with the live shells. Trim their centres at first contact with the room walls.
	var half_room := Vector2(ROOM.XL)*0.5 - Vector2.ONE*T.ENEMY_RADIUS
	var limit := T.ENEMY_LIFE*10.0
	if absf(direction.x) > 1.0e-8:
		limit = minf(limit,(signf(direction.x)*half_room.x-origin.x)/direction.x)
	if absf(direction.z) > 1.0e-8:
		limit = minf(limit,(signf(direction.z)*half_room.y-origin.z)/direction.z)
	var side := Vector3(direction.z,0,-direction.x) * T.ENEMY_RADIUS
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	while along < limit:
		var a := origin + direction*along
		var b := origin + direction*minf(along+0.40,limit)
		if doubled:
			_strip(mesh,a,b,-side,-side*0.44)
			_strip(mesh,a,b,side*0.44,side)
		else:
			_strip(mesh,a,b,-side,side)
		along += 0.76
	mesh.surface_end()
	return mesh


func _strip(mesh: ImmediateMesh, a: Vector3, b: Vector3, left: Vector3, right: Vector3) -> void:
	for vertex: Vector3 in [a+left,a+right,b+right,a+left,b+right,b+left]:
		mesh.surface_add_vertex(vertex)
