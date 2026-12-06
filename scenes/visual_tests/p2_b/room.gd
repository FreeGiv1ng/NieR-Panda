extends "res://scripts/world/room_shell.gd"


func _ready() -> void:
	super()
	_build_probes()


func set_gates_open(open: bool) -> void:
	$Gates.visible = not open


func set_diagnostics(enabled: bool) -> void:
	$Diagnostics.visible = enabled


func _build_probes() -> void:
	var ink := _matte(Color("#345256"), 0.82)
	var x_edge := floori(clear_columns * 0.5)
	var z_edge := floori(clear_rows * 0.5)
	# 0.80×0.24×0.80 量块作近一格低目标对照。
	for x in [-x_edge, 0, x_edge]:
		for z in [-z_edge, 0, z_edge]:
			_box($Diagnostics, "Gauge_%d_%d" % [x, z], Vector3(x, 0.12, z), Vector3(0.8, 0.24, 0.8), ink)
	# 两枚同尺寸贴地薄片测相机侧墙后盲区。中心离墙分别为 0.14、0.55 格。
	_box($Diagnostics, "LipProbe", Vector3(4, 0.045, z_edge + 0.36), Vector3(0.2, 0.09, 0.2), ink)
	_box($Diagnostics, "InsetProbe", Vector3(5, 0.045, z_edge - 0.05), Vector3(0.2, 0.09, 0.2), ink)
