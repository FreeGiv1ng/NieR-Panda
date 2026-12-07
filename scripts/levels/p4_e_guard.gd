extends RefCounted

## P4-E trial configurations. Times are measured from the actual combat
## boundary, including after a retreat through the preparation area.
const WARNING := 0.90
const WAIT := 2.5
# Ordered by batch, then node attackers before pursuers. Zero means that
# the catalog default first volley applies. Added identities are optional
# in the five-versus-eight composition comparison, never a clear condition.
const PLAN := [
	["R5.A1","N01",Vector3(0,0,-6),0.0,false,0.0],
	["R5.A2","N01",Vector3(-4,0,-6),0.0,true,1.35],
	["R5.B1","N01",Vector3(-7,0,-2),10.0,false,0.0],
	["R5.B2","N04",Vector3(7,0,-1),10.0,false,0.0],
	["R5.B3","N04",Vector3(3,0,-6),10.0,true,0.0],
	["R5.C1","N02",Vector3(7,0,-5),22.0,false,0.0],
	["R5.C3","N01",Vector3(-5,0,-4),22.0,true,1.30],
	["R5.C2","N04",Vector3(-7,0,-5),22.0,false,0.0],
]


static func prepare(session, blocking := true) -> void:
	if session.card == &"R5" and session.mission.status == "active" and not session.mission.roster_sealed:
		session.mission.deadline = INF
		session.infection_view.set_guard_blocking(blocking)


static func start(session, expanded := true, node_first := false) -> bool:
	if session.card != &"R5" or not session.deploy_enemies([],{}, {},0):
		return false
	var deployment = session.deployment
	if not deployment.limit_waves(8 if expanded else 5,6 if expanded else 4):
		return false
	var at: float = session.logic_seconds
	for row: Array in PLAN:
		if row[4] and not expanded:
			continue
		var settings := {"hp":3 if row[1]=="N02" else 1}
		if row[1] != "N04":
			settings.merge({"aim":"node","node_damage_allowed":true,"intended_target":"node"})
			if row[5] > 0:
				settings.first = row[5]
		var actor := {"key":row[0],"kind":row[1],"required":false,"overrides":settings}
		if not deployment.request_wave(actor,[row[2]],at+float(row[3]),WARNING,WAIT):
			return false
	session.mission.deadline = at + session.mission.GUARD_DURATION
	session.mission.node_first = node_first
	return true
