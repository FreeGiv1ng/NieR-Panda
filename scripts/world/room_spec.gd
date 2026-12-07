extends Resource

# Only spatial fields from LEVEL_DESIGN. The positions are reference starts.
const S := Vector2i(15, 13)
const M := Vector2i(21, 17)
const L := Vector2i(25, 21)
const XL := Vector2i(29, 25)
const SIZES := {&"T1": S, &"T2": S, &"R1": M, &"R2": M, &"R3": L,
	&"R4": M, &"R5": M, &"R5-S": M, &"R6": L, &"B": XL}
const STARTS := {
	&"T1": Vector3(0, 0, 4), &"T2": Vector3(0, 0, 4),
	&"R1": Vector3(-1, 0, 6), &"R2": Vector3(-1, 0, 6), &"R3": Vector3(0, 0, 8),
	&"R4": Vector3(-1, 0, 6), &"R5": Vector3(-2, 0, 6), &"R6": Vector3(0, 0, 8),
	&"R5-S": Vector3(-9, 0, 0), &"B": Vector3(0, 0, 10),
}

@export var card: StringName = &"R1"


func is_valid() -> bool:
	return SIZES.has(card)


func clear_size() -> Vector2i:
	return SIZES[card]


func start_position() -> Vector3:
	return STARTS[card]


func has_entry() -> bool:
	return card not in [&"T1", &"R1", &"R4"]


func has_exit() -> bool:
	return card not in [&"R6", &"B"]
