extends "res://tools/p4_b/route.gd"

# Alternate production route, retaining all tutorial, storage, return and
# zero-purification R2 checks in the inherited driver.
func r1(_clean_first: bool) -> bool:
	scenario = "three direct file pulses and a repeat"
	if not await resolve_enemies(): return false
	var effective := []
	for point in [Vector2(-4,4),Vector2(-4,4),Vector2(-5,-5),Vector2(5,-3)]:
		if not await pulse_at(point): return false
		effective.append([s.grid.is_clean("R1","A"),s.grid.is_clean("R1","C"),
			s.grid.is_clean("R1","B"),str(s.mission.status)])
	check("direct A then repeated A, direct C, direct B",effective==[
		[true,false,false,"active"],[true,false,false,"active"],
		[true,true,false,"active"],[true,true,true,"success"]],effective)
	if not await walk(Vector2(0,-6.5)) or not await walk(Vector2(0,-11)): return false
	if not await pulse_at(Vector2(0,-11)): return false
	return await station(1)
