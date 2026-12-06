extends RefCounted

const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
const Hall := preload("res://scenes/visual_tests/p2_e/functions/hall.gd")
const Ground := preload("res://scenes/visual_tests/p2_e/infection/presets.gd")

# Production identities and placement sources. Gallery positions and the two
# endpoints of the transfer demonstration are independent inspection samples.
const CATALOG := {
	"R1.A": ["file", "R1"], "R1.B": ["file", "R1"], "R1.C": ["file", "R1"],
	"F": ["file", "中段休整区"], "Capacity": ["crystal", "中段休整区"],
	"H-01": ["repair", "LINK-02"], "H-02": ["repair", "LINK-03"], "H-03": ["repair", "LINK-04"],
	"CP-01": ["checkpoint", "系统异常剧情区"], "CP-02": ["checkpoint", "中段休整区"],
	"CP-03": ["checkpoint", "LINK-05"], "CP-BOSS": ["checkpoint", "CORE ACCESS"],
	"R5": ["guardian", "R5"], "P-01": ["portal", "系统异常剧情区"],
	"P-02": ["portal", "中段休整区"], "P-03": ["portal", "R6 出口"]
}
const SHOULD := ["F", "Capacity"]
const GALLERY := {"R1.A": Vector2(-4,-2), "H-01": Vector2(0,-2), "CP-01": Vector2(4,-2),
	"Capacity": Vector2(-4,2), "R5": Vector2(0,2), "P-01": Vector2(4,2)}
const REPAIR_CENTER := Vector2(-3,-11)
const REPAIR_REACH := 1.1
const CP03_CENTER := Vector2(0,-10)
const REST := {"F": Vector2(-2,0), "Capacity": Vector2(3,0), "CP-02": Vector2(0,-2), "P-02": Vector2(0,-4)}
const GUARDIAN := Vector2(0,4)
const ARRIVAL := Vector2(0,3)
const DIAGNOSTIC_FILES := {"Rear": Vector2(0,-4.05), "Front": Vector2(0,0.3), "Wall": Vector2(2,11.96)}
const PLAYER_START := {"gallery": Vector2(0,4.5), "r1": Vector2(-1,6), "repair": Vector2(0,-9.5),
	"checkpoint": Vector2(0,-9), "rest": Vector2(0,4), "r5": Vector2(-2,6),
	"core": ARRIVAL, "transport": Vector2(-3,0), "occlusion": Vector2(-1.8,2)}

static func centers(exhibit: String) -> Dictionary:
	match exhibit:
		"gallery": return GALLERY.duplicate()
		"r1":
			var result := {}
			for zone in Ground.zones("R1"):
				result["R1." + zone.id] = Vector2(zone.center)
			return result
		"repair": return {"H-01": REPAIR_CENTER}
		"checkpoint": return {"CP-03": CP03_CENTER}
		"rest": return REST.duplicate()
		"r5": return {"R5": GUARDIAN}
		"core": return {"CP-BOSS": Vector2.ZERO}
		"transport": return {"P-03": Vector2(-3,0)}
		"occlusion": return DIAGNOSTIC_FILES.duplicate()
	return {}

# External illustrative conditions used by the inspection; no run or save data.
static func portal_available(id: String, flags: Dictionary) -> bool:
	match id:
		"P-01": return flags.get("story", false) and flags.get("CP-01", "") == "active"
		"P-02": return flags.get("CP-02", "") in ["active", "skipped"]
		"P-03": return flags.get("R6", "") == "success"
	return false

static func make_room(exhibit: String) -> Node3D:
	if exhibit in ["repair", "checkpoint"]:
		var corridor := Profiles.ROOM.instantiate()
		corridor.set_script(Hall)
		corridor.has_annex = exhibit == "repair"
		return corridor
	if exhibit == "core":
		var access := Profiles.ROOM.instantiate()
		access.clear_columns = 13
		access.clear_rows = 11
		access.get_node("Camera3D").position *= 15.0 / 21.0
		return access
	var profile := 0
	if exhibit in ["r1", "r5"]:
		profile = 1
	elif exhibit == "occlusion":
		profile = 3
	return Profiles.create(profile)
