extends Node2D


func _draw() -> void:
	# P2-B approved broken cross in the 1920 x 1080 reference viewport.
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(direction * 4.0, direction * 14.0, Color("#e9e5d8"), 4.0)
		draw_line(direction * 5.0, direction * 13.0, Color("#343a34"), 2.0)
