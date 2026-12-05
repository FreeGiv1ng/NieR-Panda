extends "res://scenes/visual_tests/p2_b/inspection.gd"


func _input(event: InputEvent) -> void:
	super._input(event)
	if is_node_ready() and focused:
		$Stage/Room/Gallery.handle_key(event)
