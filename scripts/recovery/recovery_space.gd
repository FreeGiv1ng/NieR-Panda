extends "res://scripts/world/room_spec.gd"

# The nine combat cards keep their authored geometry. Connector test shells
# enclose the real local function coordinates until P4 deploys joined corridors.
const SAFE_SIZES := {
	&"STORY": Vector2i(11, 9), &"REST": Vector2i(15, 13), &"ACCESS": Vector2i(13, 11),
	&"LINK-02": Vector2i(9, 5), &"LINK-03": Vector2i(9, 5),
	&"LINK-04": Vector2i(9, 5), &"LINK-05": Vector2i(3, 5)
}


func is_valid() -> bool:
	return super.is_valid() or SAFE_SIZES.has(card)


func clear_size() -> Vector2i:
	return SAFE_SIZES[card] if SAFE_SIZES.has(card) else super.clear_size()


func start_position() -> Vector3:
	match card:
		&"STORY", &"ACCESS": return Vector3(0, 0, 3)
		&"REST": return Vector3(0, 0, 4)
		&"LINK-02", &"LINK-03", &"LINK-04", &"LINK-05": return Vector3(0, 0, 1.5)
	return super.start_position()
