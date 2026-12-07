extends RefCounted

# Coordinates are local to the named room or connector, with sector-local
# origins from LEVEL_DESIGN. A transport never makes two sectors adjacent.
const FRAMES := {
	"T1":["SCAN",0], "T2":["SCAN",-17], "STORY":["SCAN",-32],
	"R1":["DATA",0], "LINK-02":["DATA",-11], "R2":["DATA",-22],
	"LINK-03":["DATA",-33], "R3":["DATA",-46], "REST":["DATA",-67],
	"R4":["PROCESS",0], "LINK-04":["PROCESS",-11], "R5":["PROCESS",-22],
	"R5-S":["PROCESS",-22,27],
	"LINK-05":["PROCESS",-32], "R6":["PROCESS",-45],
	"ACCESS":["CORE",0], "B":["CORE",-22]
}
const RADII := {5:1.4, 13:2.0, 21:2.4, 29:3.0, 37:3.4}
const DAMAGE := 1
const INERTIA := 2
# [qualified id, integer local center, template size, floor mask]
const REGIONS := [
	["R1.A",Vector2i(-4,1),5,0], ["R1.B",Vector2i(5,-3),5,0], ["R1.C",Vector2i(-5,-3),5,0],
	["R2.A",Vector2i(-4,0),29,DAMAGE], ["R2.B",Vector2i(4,1),21,INERTIA],
	["R3.A",Vector2i(-7,-5),21,0], ["R3.B",Vector2i(7,-5),21,0], ["R3.C",Vector2i(-7,0),13,0],
	["R3.D",Vector2i(6,3),21,INERTIA], ["R3.E",Vector2i(-6,3),5,0], ["R3.S",Vector2i(0,-5),0,0],
	["R6.A",Vector2i(-4,3),21,INERTIA], ["B.A",Vector2i(-6,3),29,DAMAGE], ["B.B",Vector2i(6,3),29,INERTIA],
	["LINK-02.H-01",Vector2i(-3,0),0,0], ["LINK-03.H-02",Vector2i(-3,0),0,0],
	["LINK-04.H-03",Vector2i(-3,0),0,0], ["REST.F",Vector2i(-2,0),0,0], ["B.ROOT",Vector2i(0,-2),0,0],
]
const CHILDREN := {
	"R1.B":["R1.C"], "R3.S":["R3.A","R3.B"], "R3.A":["R3.C"],
	"B.ROOT":["R1.A","R1.B","R2.A","R2.B","R3.S","R3.D","R3.E","R6.A",
		"LINK-02.H-01","LINK-03.H-02","LINK-04.H-03","REST.F","B.A","B.B"]
}
const SOURCE_TARGETS := ["R3.A","R3.B","R3.C"]
# Placement is optional for future layouts. Keep those identities and gates
# available without borrowing gallery-only positions.
const FUNCTIONS := {
	"R1.A":["file","R1","R1.A"], "R1.B":["file","R1","R1.B"], "R1.C":["file","R1","R1.C"],
	"F":["file","REST","REST.F"], "Capacity":["crystal","REST",Vector2(3,0)],
	"H-01":["repair","LINK-02","LINK-02.H-01"], "H-02":["repair","LINK-03","LINK-03.H-02"], "H-03":["repair","LINK-04","LINK-04.H-03"],
	"CP-01":["checkpoint","STORY",Vector2.ZERO], "CP-02":["checkpoint","REST",Vector2(0,-2)],
	"CP-03":["checkpoint","LINK-05",Vector2.ZERO], "CP-BOSS":["checkpoint","ACCESS",Vector2.ZERO],
	"R5":["guardian","R5",Vector2(0,4)], "P-01":["portal","STORY",null],
	"P-02":["portal","REST",Vector2(0,-4)], "P-03":["portal","R6",null]
}
const SHOULD := ["F","Capacity"]
const UPSTREAM := {"H-01":"R1","H-02":"R2","H-03":"R4"}

static func origin(room: String) -> Vector3:
	var frame: Array = FRAMES[room]
	return Vector3(frame[2] if frame.size() > 2 else 0, 0, frame[1])

static func template(size: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if size == 0:
		return result
	var radius: float = RADII[size]
	var span := floori(radius)
	for z in range(-span,span+1):
		for x in range(-span,span+1):
			if x*x + z*z <= radius*radius:
				result.append(Vector2i(x,z))
	return result


# A bounded topological pass reports a configuration error before installation.
static func validate(rows: Array, edges: Dictionary) -> String:
	var degrees := {}
	for row in rows:
		if not row is Array or row.size() != 4:
			return "invalid region record"
		if not row[0] is String:
			return "non-string region identity"
		var id: String = row[0]
		if id.count(".") != 1 or id.get_slice(".",1).is_empty() or not FRAMES.has(id.get_slice(".",0)):
			return "invalid identity " + id
		if degrees.has(id):
			return "duplicate identity " + id
		if not row[1] is Vector2i or (row[2] != 0 and not RADII.has(row[2])) or row[3] not in [0,DAMAGE,INERTIA]:
			return "invalid template " + id
		degrees[id] = 0
	for parent in edges:
		if not degrees.has(parent):
			return "unknown parent " + str(parent)
		if not edges[parent] is Array:
			return "invalid child list " + str(parent)
		for child in edges[parent]:
			if not degrees.has(child):
				return "unknown child " + str(child)
			degrees[child] += 1
	var queue := []
	for id in degrees:
		if degrees[id] == 0:
			queue.append(id)
	var i := 0
	while i < queue.size():
		for child in edges.get(queue[i],[]):
			degrees[child] -= 1
			if degrees[child] == 0:
				queue.append(child)
		i += 1
	return "" if i == degrees.size() else "cycle in infection dependencies"
