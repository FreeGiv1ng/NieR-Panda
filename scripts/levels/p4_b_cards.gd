extends RefCounted

## DEC-120 first room trials. These overrides are applied by Deployment to
## each enrolled actor. Historical catalog and fixture defaults remain usable.
const HEALTH := {"N01":1, "N04":1, "N04-S":1, "N02":3, "N03":3, "N03-R":3,
	"S-V01":5, "S-V02":5}
const ROOMS := {
	"T1":[["N01", "N01", Vector3(0,0,-3), {}]],
	"T2":[["N03", "N03", Vector3(-2,0,-2), {"pattern":"round"}],
		["N01", "N01", Vector3(4,0,-3), {"first":0.5, "period":1.8}]],
	"R1":[["N02", "N02", Vector3(0,0,-1), {}],
		["Left", "N01", Vector3(-7,0,-5), {"first":1.30}],
		["Right", "N01", Vector3(7,0,-5), {"first":1.80}]],
	"R2":[["N04", "N04", Vector3(-4,0,-4), {}],
		["N04-S", "N04-S", Vector3(6,0,-6), {}],
		["Flank", "N04", Vector3(7,0,-2), {}]],
	"R3":[["N03-R", "N03-R", Vector3(-2,0,-1), {}],
		["N03", "N03", Vector3(7,0,0), {"pattern":"YNYN"}],
		["N01", "N01", Vector3(4,0,-4), {"first":1.10}],
		["N04", "N04", Vector3(-9,0,-2), {}]],
	"R4":[["S-V01", "S-V01", Vector3(-5,0,-2), {}],
		["S-V02", "S-V02", Vector3(5,0,-4), {}],
		["N01", "N01", Vector3(6,0,0), {}],
		["WestGun", "N01", Vector3(-8,0,-5), {"first":1.35}],
		["EastGun", "N01", Vector3(8,0,3), {"first":1.85}],
		["WestChaser", "N04", Vector3(-8,0,2), {}],
		["EastChaser", "N04", Vector3(8,0,-5), {}]],
	"R6":[["S-V02", "S-V02", Vector3(-6,0,-5), {}],
		["S-V01", "S-V01", Vector3(6,0,-5), {}],
		["N03-R", "N03-R", Vector3(1,0,-1), {"pattern":"YNYN"}]],
}
const R6_ARROWS := [
	["WestGun", "N01", Vector3(-10,0,-3), {"first":1.35}],
	["EastGun", "N01", Vector3(10,0,-6), {"first":1.85}],
	["WestChaser", "N04", Vector3(-9,0,3), {}],
	["EastChaser", "N04", Vector3(10,0,4), {}]]


static func roster(card: String, expanded := true) -> Array:
	var result := []
	var rows: Array = ROOMS.get(card, [])
	if card == "R6" and expanded:
		rows = rows + R6_ARROWS
	for row: Array in rows:
		var config: Dictionary = row[3].duplicate()
		config.hp = HEALTH[row[1]]
		result.append({"key":card + "." + row[0], "kind":row[1], "point":row[2],
			"required":true, "overrides":config})
	return result


static func protections(card: String) -> Dictionary:
	if card == "R6":
		return {"R6.S-V01":"R6.S-V02"}
	return {"R4.N01":"R4.S-V02"} if card == "R4" else {}


static func sources(card: String) -> Dictionary:
	if card == "R6":
		return {"R6.S-V01":{"points":[Vector3(8,0,0),Vector3(4,0,1)],
			"child_kind":"N04","child_hp":HEALTH.N04,"total":2,"live":2,"required":true}}
	if card != "R4":
		return {}
	return {"R4.S-V01":{"points":[Vector3(-7,0,0),Vector3(-3,0,0)],
		"first":1.8,"interval":3.0,"warning":0.9,"child_kind":"N04",
		"child_hp":HEALTH.N04,"total":2,"live":2,"required":true}}


static func budget(card: String) -> int:
	return 2 if card in ["R4","R6"] else 0
