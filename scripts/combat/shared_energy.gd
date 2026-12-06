extends RefCounted

const T := preload("res://scripts/combat/tuning.gd")
const COSTS := {"shot": T.SHOT_COST, "dash": T.DASH_COST, "pulse": T.PULSE_COST}

# Consumers may record the journal externally. Runtime storage stays bounded
# by the number of active supply sources, independent of session duration.
signal recorded(row: Dictionary)

var energy := T.ENERGY_MAX:
	set(value):
		if is_finite(value):
			energy = clampf(value, 0.0, T.ENERGY_MAX)
var attacking := false
var fast_after := T.REGEN_DELAY
var pulse_ready := 0.0
var clock := 0.0
var active := true
var session_id: int
var generation: int
var _sequence := 0
var _supplies := {}


func _init(owner_id: int, run: int) -> void:
	session_id = owner_id
	generation = run


func set_attack(at: float, held: bool, funded_through := INF) -> void:
	if not active:
		return
	advance_to(minf(at, funded_through))
	if attacking and not held:
		fast_after = at + T.REGEN_DELAY
	attacking = held


func advance_to(at: float) -> void:
	if not active or not is_finite(at) or at <= clock:
		return
	var start := clock
	clock = at
	var slow_time := at - start if attacking else clampf(fast_after - start, 0.0, at - start)
	var gain := T.COMBAT_REGEN * slow_time + T.FAST_REGEN * (at - start - slow_time)
	_credit("natural", at, gain, {"from":start, "combat_seconds":slow_time})
	if not _supplies.is_empty():
		var rate: float = _supplies.values().max()
		_credit("supply", at, rate * (at - start), {"from":start, "rate":rate})


# The owner changes an effective source at a settled logical boundary.
# A zero rate removes it; overlapping sources contribute the highest rate.
func set_supply(source: StringName, rate: float, at: float) -> bool:
	if not active or source == &"" or not is_finite(rate) or rate < 0 or not is_finite(at) or at < clock:
		return false
	advance_to(at)
	if rate == 0:
		_supplies.erase(source)
	else:
		_supplies[source] = rate
	return true


func request(kind: String, at: float, reason: String = "", funded_through := INF) -> bool:
	if not active or not COSTS.has(kind) or not is_finite(at) or at < clock - T.TIME_EPS:
		return false
	advance_to(minf(at, funded_through))
	var cost: float = COSTS[kind]
	if reason.is_empty() and kind == "pulse" and at + 1e-12 < pulse_ready:
		reason = "cooldown"
	if reason.is_empty() and energy + 1e-12 < cost:
		reason = "insufficient"
	var before := energy
	if reason.is_empty():
		energy = maxf(energy - cost, 0.0)
		fast_after = at + T.REGEN_DELAY
		if kind == "pulse":
			pulse_ready = at + T.PULSE_COOLDOWN
	_row(kind, at, before, reason.is_empty(), reason, cost, 0.0, {})
	return reason.is_empty()


func credit_graze(at: float, shot_id: int) -> void:
	if active:
		advance_to(at)
		_credit("graze", at, T.GRAZE_REWARD, {"id":shot_id})


# The caller has published the checkpoint and paused the session clock.
# Set the configured balance once, including a zero-delta receipt at full energy.
func checkpoint_reset(checkpoint: String, fingerprint: String, at: float, target: float) -> int:
	if not active:
		return 0
	var before := energy
	energy = target
	return _row("checkpoint_reset", at, before, true, "", target - before, 0.0,
		{"checkpoint":checkpoint, "fingerprint":fingerprint, "target":target})


func close(at: float) -> void:
	advance_to(at)
	active = false
	attacking = false
	_supplies.clear()


func _credit(kind: String, at: float, amount: float, extra: Dictionary) -> void:
	var before := energy
	energy = minf(T.ENERGY_MAX, before + amount)
	_row(kind, at, before, true, "", amount, maxf(0, amount - (energy - before)), extra)


func _row(kind: String, at: float, before: float, accepted: bool, reason: String,
		nominal: float, overflow: float, extra: Dictionary) -> int:
	_sequence += 1
	var sequence := _sequence
	extra.merge({"session_id":session_id, "generation":generation, "sequence":sequence,
		"kind":kind, "time":at, "accepted":accepted, "reason":reason, "before":before,
		"nominal":nominal, "actual":energy - before, "overflow":overflow, "balance":energy})
	recorded.emit(extra)
	return sequence
