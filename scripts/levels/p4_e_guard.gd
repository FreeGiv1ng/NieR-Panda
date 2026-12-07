extends RefCounted

## Historical P4-E fixtures. Times are measured from the actual combat
## boundary, including after a retreat through the preparation area.
const Cards := preload("res://scripts/levels/p4_b_cards.gd")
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


# Ordered necessary identities in the current campaign. Positions are room-local.
# Each wave gets the full warning, including after a candidate location changes.
const WAVES := {
	"R5":[
		[["N01",0,-6,"node"],["N04",-7,-2],["N01",7,-4],["N04",4,-6]],
		[["N01",-5,-6,"node"],["N02",6,-5],["N04",-7,0],["N01",3,-4],["N04",7,1]],
		[["N01",5,-6,"node"],["N01",-6,-5,"node"],["N02",0,-4],["N04",-7,0],["N04",7,1],["N01",-3,-6]]],
	"R5-S":[
		[["S-V02",5,-5],["N01",1,-5],["N04",7,2],["N01",-2,4],["N04",4,5]],
		[["S-V01",6,-4],["N03",1,-4],["N04",6,3],["N01",-4,-4],["N01",2,5],["N04",-2,3]]]
}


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
	session.mission.start_guard_clock(at)
	session.mission.node_first = node_first
	return true

static func start_waves(session) -> bool:
	var room := str(session.card)
	if not WAVES.has(room):
		return false
	var batches := []
	for index in WAVES[room].size():
		var batch := []
		for slot in WAVES[room][index].size():
			var spec: Array = WAVES[room][index][slot]
			var id := "%s.W%d.%d" % [room,index+1,slot+1]
			var kind: String = spec[0]
			var settings := {"hp":Cards.HEALTH[kind]}
			if spec.size() == 4:
				settings.merge({"aim":"node","intended_target":"node","node_damage_allowed":true,
					"first":1.5 + 0.3 * slot, "period":2.15})
			if kind == "N03":
				settings.pattern = "YNYN"
			var actor := {"key":id,"kind":kind,"required":true,"overrides":settings}
			if room == "R5-S" and index == 0 and slot == 1:
				actor.protector = "R5-S.W1.1"
			if kind == "S-V01":
				actor.source = {"points":[Vector3(6,0,0),Vector3(2,0,1)],"child_kind":"N04",
					"child_hp":1,"required":true,"total":2,"live":2,"first":1.8,"interval":3.0,"warning":WARNING}
			actor.points = [Vector3(spec[1],0,spec[2]), Vector3(8,0,-6), Vector3(-8,0,6)]
			batch.append(actor)
		batches.append(batch)
	if not session.deploy_enemies([],{}, {},2 if room == "R5-S" else 0):
		return false
	var at: float = session.logic_seconds
	session.mission.deadline = INF
	if room == "R5":
		session.mission.guard_started_at = at
	session.deployment.begin_sequence(batches, 6, WARNING, at, session.room.get_node("Cleaner").position)
	return true
