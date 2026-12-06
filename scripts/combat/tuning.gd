extends RefCounted

# Flight and cadence from the archived P1.V tuning. Enemy radius follows DEC-109.
const SHOT_INTERVAL := 0.16
const SHOT_HEIGHT := 0.58
const PLAYER_SPEED := 16.0
const ENEMY_SPEED := 5.0
const PLAYER_LIFE := 1.6
const ENEMY_LIFE := 4.8
const ENEMY_RADIUS := 0.4425
const HURT_RADIUS := 0.30
const BASE_HP := 5
const HURT_PROTECTION := 1.0
const TIME_EPS := 0.0000001 # seconds, independent of render and physics rates
