extends Node3D

# All transient marks belong to this local preview. Their progress is sampled
# externally, so pause, backwards seek and replay use the same geometry.
const PULSE_SECONDS := 0.28
const FLOW_SECONDS := 0.67
const FLOW_STAGGER := 0.32
const PULSE_SHADER := preload("res://scenes/visual_tests/p2_e/infection/pulse.gdshader")

var disk := MeshInstance3D.new()
var disk_material := ShaderMaterial.new()
var lanes: Array[Node3D] = []
var injections: Array[MeshInstance3D] = []


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(9.0, 9.0)
	disk.name = "ReleaseField"
	disk.mesh = plane
	disk_material.shader = PULSE_SHADER
	disk.material_override = disk_material
	add_child(disk)
	disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var chip := BoxMesh.new()
	chip.size = Vector3(0.128, 0.016, 0.35)
	var flow_ink := StandardMaterial3D.new()
	flow_ink.albedo_color = Color("#649993")
	flow_ink.roughness = 0.91
	for index in 3:
		var lane := Node3D.new()
		lane.name = "GroundLink%d" % (index + 1)
		add_child(lane)
		lanes.append(lane)
		for i in 5:
			var piece := MeshInstance3D.new()
			piece.mesh = chip
			piece.material_override = flow_ink
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lane.add_child(piece)

	var imprint := PlaneMesh.new()
	imprint.size = Vector2(1.0, 1.0)
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("#24212f")
	ink.roughness = 0.90
	for i in 3:
		var patch := MeshInstance3D.new()
		patch.mesh = imprint
		patch.material_override = ink
		patch.rotation.y = PI / 4
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)
		injections.append(patch)
	clear()


func clear() -> void:
	disk.hide()
	for batch in lanes:
		batch.hide()
	for patch in injections:
		patch.hide()


func sample_event(event: Dictionary, age: float, centers: Dictionary) -> void:
	clear()
	if event.is_empty() or age < 0:
		return
	if event.action == "pulse" and age < PULSE_SECONDS:
		disk.position = Vector3(event.at.x, 0.048, event.at.y)
		disk_material.set_shader_parameter("strength", 1.0 - smoothstep(0.0, PULSE_SECONDS, age))
		disk.show()
	var reached := {}
	# Cleanse links carry a low horizontal packet. Reinfection uses only a
	# short dark imprint on each restored anchor.
	for k in (event.edges.size() if event.action == "pulse" else 0):
		var pair: Array = event.edges[k]
		var depth := int(reached.get(pair[0], 0))
		reached[pair[1]] = depth + 1
		var travel := (age - depth * FLOW_STAGGER) / FLOW_SECONDS
		if travel <= 0 or travel >= 1 or k >= lanes.size():
			continue
		var start: Vector2 = Vector2(centers[pair[0]])
		var finish: Vector2 = Vector2(centers[pair[1]])
		var path := finish - start
		var lane: Node3D = lanes[k]
		lane.show()
		for j in lane.get_child_count():
			var piece: MeshInstance3D = lane.get_child(j)
			var u := (travel - j * 0.056) / 0.776
			piece.visible = u > 0.0 and u < 1.0
			if piece.visible:
				var point := start + path * u
				piece.position = Vector3(point.x, 0.067, point.y)
				piece.rotation.y = atan2(path.x, path.y)
	if event.action == "reinfect" and age < 0.36:
		for j in event.restored.size():
			var center: Vector2i = centers[event.restored[j]]
			var patch: MeshInstance3D = injections[j]
			patch.position = Vector3(center.x, 0.031, center.y)
			var extent := lerpf(1.35, 0.06, smoothstep(0.0, 0.36, age))
			patch.scale = Vector3(extent, 1.0, extent)
			patch.show()
