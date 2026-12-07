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
}


static func roster(card: String) -> Array:
	var result := []
	for row: Array in ROOMS.get(card, []):
		var config: Dictionary = row[3].duplicate()
		config.hp = HEALTH[row[1]]
		result.append({"key":card + "." + row[0], "kind":row[1], "point":row[2],
			"required":true, "overrides":config})
	return result
