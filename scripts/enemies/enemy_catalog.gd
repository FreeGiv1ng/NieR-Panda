extends RefCounted

# An instance receives its own validated copy. Attack phase is measured from its birth.
const BLOCK := preload("res://assets/models/p2_c/block_black.tscn")
const SHIELD := preload("res://assets/models/p2_c/block_shield.tscn")
const CYLINDER := preload("res://assets/models/p2_c/cylinder.tscn")
const SPHERE := preload("res://assets/models/p2_c/sphere.tscn")
const KINDS := {
	"N01": [BLOCK, 12, 0.55, 0.76], "N02": [CYLINDER, 12, 0.50, 0.51],
	"N03": [CYLINDER, 18, 0.50, 0.51], "N03-R": [CYLINDER, 20, 0.50, 0.51],
	"N04": [BLOCK, 10, 0.55, 0.76], "N04-S": [SHIELD, 12, 0.55, 0.76],
	"S-V01": [SPHERE, 12, 0.59, 0.60], "S-V02": [SPHERE, 8, 0.59, 0.60]
}
const MIN_PERIOD := 1.0 / 60.0
const PATTERNS := ["Y", "N", "YNYN", "YYNN", "round", "combined"]


static func config(kind: String, overrides: Dictionary = {}) -> Dictionary:
	if not KINDS.has(kind):
		return {}
	var row: Array = KINDS[kind]
	var result := {"hp": row[1], "yaw_degrees": 0.0}
	if kind in ["N01", "N02", "N03", "N03-R"]:
		result.merge({"first": 0.8, "period": 1.55, "pattern": "Y", "count": 1})
		match kind:
			"N01", "N02":
				result.merge({"aim": "player", "node_damage_allowed": false, "intended_target": "player"})
				if kind == "N02":
					result.count = 5
					result.fan_degrees = 60.0
			"N03":
				result.first = 1.4
				result.period = 1.8
				result.count = 16
				result.ring_offset_degrees = 0.0
			"N03-R":
				result.first = 0.5
				result.period = 0.25
				result.count = 4
				result.spin_degrees = 45.0
				result.active_time = 3.0
				result.rest_time = 2.0
	elif kind in ["N04", "N04-S"]:
		result.move_speed = 3.0 if kind == "N04" else 2.6
		if kind == "N04-S":
			result.turn_degrees = 90.0
	for field: Variant in overrides:
		if not result.has(field):
			return {}
		var value: Variant = overrides[field]
		match typeof(result[field]):
			TYPE_FLOAT:
				if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
					return {}
			TYPE_INT:
				if value is not int:
					return {}
			_:
				if typeof(value) != typeof(result[field]):
					return {}
		result[field] = value
	if result.hp < 1 or result.get("move_speed", 1.0) < 0 or result.get("turn_degrees", 1.0) < 0:
		return {}
	if result.has("pattern"):
		if result.pattern not in PATTERNS or result.period < MIN_PERIOD or result.first < 0.0:
			return {}
		if result.count < 1 or result.count > 64 or (kind == "N01" and result.count != 1) or (kind == "N03-R" and result.count != 4):
			return {}
		if result.get("aim", "player") not in ["player", "node"] or str(result.get("intended_target", "player")).is_empty():
			return {}
		if result.get("fan_degrees", 0.0) < 0 or result.get("fan_degrees", 0.0) > 180.0:
			return {}
		if kind == "N03-R":
			var cycle: float = result.active_time + result.rest_time
			if result.active_time <= 0 or result.rest_time < 0 or not is_finite(cycle) or cycle < MIN_PERIOD:
				return {}
	result.model = row[0]
	result.radius = row[2]
	result.safety_radius = row[3]
	return result


static func bullet_kind(pattern: String, index: int, volley: int) -> String:
	match pattern:
		"Y": return "y"
		"N": return "n"
		"YNYN": return "y" if index % 2 == 0 else "n"
		"YYNN": return "y" if index % 4 < 2 else "n"
		"round": return "y" if volley % 2 == 0 else "n"
		_: return "y" if (index + volley) % 2 == 0 else "n"
