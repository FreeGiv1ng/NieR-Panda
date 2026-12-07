extends "res://tools/p4_e/route.gd"

# Replay the original final assertion with a legal five-HP approach to CP-02.
func cp_choice(skip_it: bool) -> bool:
	if not await return_trip() or not await walk(Vector2(0,-69)): return false
	key(KEY_E)
	if not press_button("跳过此点" if skip_it else "修复并记录"): return false
	return await return_trip()
