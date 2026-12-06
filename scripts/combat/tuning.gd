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
const EXPANDED_HP := 6
const CLAIM_RADIUS := 1.1
const HURT_PROTECTION := 1.0
const TIME_EPS := 0.0000001 # seconds, independent of render and physics rates

# P3-D first-pass numerical tuning. Priority, one-time costs and eligibility
# are gameplay rules; the following magnitudes remain independently tunable.
const ENERGY_MAX := 100.0
const SHOT_COST := 4.0
const DASH_COST := 20.0
const PULSE_COST := 30.0
const COMBAT_REGEN := 8.0
const FAST_REGEN := 22.0
const REGEN_DELAY := 0.8
const DASH_SPEED := 20.0
const DASH_DURATION := 0.18
const PULSE_RADIUS := 4.5
const PULSE_COOLDOWN := 2.5
const GRAZE_RADIUS := 1.10
const GRAZE_REWARD := 5.0
