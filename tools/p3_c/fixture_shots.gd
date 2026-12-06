extends RefCounted

# Synthetic trajectories for collision fixtures. Production input pays per shot.
static func player(world, origin:Vector3, direction:Vector3, born:float,
		speed:float = 16.0, damage:int = 1, life:float = 1.6) -> int:
	return world._spawn("player", origin, direction, born, speed, damage, life)
