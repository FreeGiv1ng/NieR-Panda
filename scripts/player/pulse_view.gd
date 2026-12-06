extends MeshInstance3D

# P2-E's approved release field is already full-size at birth.
const FIELD := preload("res://scenes/visual_tests/p2_e/infection/pulse.gdshader")
const FADE_SECONDS := 0.28
var _age := 0.0


static func on_resolved(event: Dictionary, room: Node3D) -> void:
	if event.type != "pulse":
		return
	var disk := new()
	disk.name = "ReleaseField"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (2.0 * event.radius)
	disk.mesh = plane
	var ink := ShaderMaterial.new()
	ink.shader = FIELD
	ink.set_shader_parameter("strength",1.0)
	disk.material_override = ink
	disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(disk)
	disk.global_position = event.center + Vector3.UP * 0.048


func _process(delta: float) -> void:
	_age += delta
	if _age >= FADE_SECONDS:
		hide()
		queue_free()
	else:
		(material_override as ShaderMaterial).set_shader_parameter(
				"strength",1.0-smoothstep(0.0,FADE_SECONDS,_age))
