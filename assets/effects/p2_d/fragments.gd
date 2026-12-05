extends MultiMeshInstance3D

const CHIP := preload("res://assets/effects/p2_d/chip.tres")

var kind: StringName
var size: float
var spread: float
var directions := PackedVector3Array()
var weights := PackedFloat32Array()
var colors := PackedColorArray()


# One native draw batch per short event. An external clock can seek every sample,
# including a paused frame or a second capture of a truncated path.
func configure(effect_kind: StringName, count: int, color_a: Color, color_b: Color,
		chip_size: float, radius: float, seed_value := 1) -> void:
	kind = effect_kind
	size = chip_size
	spread = radius
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = CHIP
	batch.instance_count = count
	batch.visible_instance_count = 0
	multimesh = batch
	directions.resize(count)
	weights.resize(count)
	colors.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in count:
		var angle := rng.randf_range(0.0, TAU)
		var height := rng.randf_range(-0.16, 0.96)
		var horizontal := sqrt(1.0 - height * height)
		directions[i] = Vector3(cos(angle) * horizontal, height, sin(angle) * horizontal)
		weights[i] = rng.randf_range(0.45, 1.0)
		colors[i] = color_a.srgb_to_linear() if rng.randf() < 0.55 else color_b.srgb_to_linear()


func sample(value: float, source: Vector3, target: Vector3) -> void:
	var p := clampf(value, 0.0, 1.0)
	if p >= 1.0:
		multimesh.visible_instance_count = 0
		hide()
		return
	show()
	global_position = source
	var path := target - source
	var count := multimesh.instance_count
	var side := Vector3(-path.z, 0.0, path.x).normalized()
	var drawn := 0
	for i in count:
		var dir := directions[i]
		var weight := weights[i]
		var order := (i + 0.5) / float(count)
		var offset := Vector3.ZERO
		var scale_factor := weight
		match kind:
			&"dissolve":
				offset = dir * spread * weight * (0.12 + 0.88 * ease(p, 0.65))
				scale_factor *= 1.0 - smoothstep(0.40, 1.0, p)
			&"reconstruct":
				offset = path + dir * spread * weight * (1.0 - p)
				scale_factor *= sin(PI * p)
			&"extract":
				# Lateral spread tapers at both ends. Along-track distance only
				# comes from the actual (possibly truncated) trajectory.
				var travel := lerpf(order, 1.0, smoothstep(0.8, 1.0, p))
				var taper := sin(PI * travel) * sin(PI * p)
				offset = path * travel + (side * dir.x + Vector3.UP * dir.y) * spread * taper
				scale_factor *= minf(p * 8.0, 1.0) * (1.0 - smoothstep(0.8, 1.0, p))
			&"transfer":
				# Staggered finite flights give the stream a visible head and tail.
				var flight := (p - order * 0.50) / 0.50
				if flight <= 0.0 or flight >= 1.0:
					continue
				var arc := sin(PI * flight)
				offset = path * flight + (side * dir.x * 0.45 + Vector3.UP * weight) * spread * arc
				scale_factor *= minf(arc * 4.0, 1.0)
			_:
				push_error("Unknown P2-D fragment kind: " + str(kind))
				break
		if scale_factor <= 0.001:
			continue
		var rotation_basis := Basis(dir, TAU * (order + 0.38 * p))
		var extent := size * scale_factor
		var axes := Vector3(extent, extent * (0.48 if i % 4 == 0 else 0.86), extent)
		multimesh.set_instance_transform(drawn, Transform3D(rotation_basis.scaled_local(axes), offset))
		multimesh.set_instance_color(drawn, colors[i])
		drawn += 1
	multimesh.visible_instance_count = drawn
