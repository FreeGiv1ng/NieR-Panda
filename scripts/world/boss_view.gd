extends Node3D

const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const T := preload("res://scripts/combat/tuning.gd")
const ROOM := preload("res://scripts/world/room_spec.gd")

var model: Node3D
var _transfer := Fragments.new()
var _lanes: Array[MeshInstance3D] = []
var _charging := false
var _direction := Vector3.ZERO
var _starts: Array = []


func setup(core: Node3D) -> void:
	model = core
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
	model.visible = session.mission.status != "success"
	if linked:
		_transfer.sample(fposmod(session.logic_seconds,0.8)/0.63,
			source.point+Vector3.UP*0.43,model.global_position+Vector3.UP*1.5)
	else:
		_transfer.hide()
	var charging: bool = active and boss.scan_charging
	if charging != _charging:
		_charging = charging
		for i in 3:
			model.set_tip_charge(i,1.0 if charging else 0.0)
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
