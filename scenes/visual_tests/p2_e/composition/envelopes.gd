extends Control

# Visible mesh bounds and root coordinates in the current inspection frame.
var actors := {}
var camera: Camera3D


static func bounds(node: Node3D) -> AABB:
	var combined := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		combined = box if first else combined.merge(box)
		first = false
	return combined


func _draw() -> void:
	if not is_instance_valid(camera):
		return
	for id in actors:
		var actor: Node3D = actors[id]
		if not is_instance_valid(actor) or not actor.is_visible_in_tree():
			continue
		var box := bounds(actor)
		if not box.has_volume():
			continue
		var rect := Rect2(camera.unproject_position(box.get_endpoint(0)), Vector2.ZERO)
		for i in range(1, 8):
			rect = rect.expand(camera.unproject_position(box.get_endpoint(i)))
		draw_rect(rect, Color("#2d5b52"), false, 1.5)
		var pos := actor.global_position
		var title := "%s  %.1f, %.1f" % [id, pos.x, pos.z]
		var at := rect.position + Vector2(0, -4)
		draw_string_outline(ThemeDB.fallback_font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color("#f3efdf"))
		draw_string(ThemeDB.fallback_font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#173e37"))

