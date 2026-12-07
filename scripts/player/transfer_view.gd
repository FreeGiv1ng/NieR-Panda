extends Node3D

const Mask := preload("res://assets/effects/p2_d/grid_mask.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")

var _mask := Mask.new()
var _fragments := Fragments.new()
var _arriving := false


func begin(cleaner: Node3D, phase: String) -> void:
	_arriving = phase == "reconstruct"
	_mask.bind(cleaner.get_node("Model/Model"))
	add_child(_fragments)
	_fragments.configure(phase, 36, Color("#68968a"), Color("#e4e9df"), 0.145, 0.85, 807)


func sample(progress: float) -> void:
	var feet := global_position + Vector3.UP * 0.35
	var raised := feet + Vector3.UP * 1.35
	var fraction := smoothstep(0.0, 1.0, progress)
	_mask.set_progress(1.0 - fraction if _arriving else fraction)
	if _arriving:
		_fragments.sample(progress, raised, feet)
	else:
		_fragments.sample(progress, feet, raised)


func finish() -> void:
	_mask.restore()
