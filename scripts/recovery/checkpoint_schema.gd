extends RefCounted

const World := preload("res://scripts/world/infection_world.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
const T := preload("res://scripts/combat/tuning.gd")
const VERSION := 1
const CONFIG := "p3-f.1"
const BRANCH_VERSION := 2
const BRANCH_CONFIG := "p4-f-r01"
# room, local interaction center, recovery position, upstream terminal
const POINTS := {
	"CP-01": ["STORY", Vector3.ZERO, Vector3(0,0,1.5), ""],
	"CP-02": ["REST", Vector3(0,0,-2), Vector3(0,0,-2), "R3"],
	"CP-03": ["LINK-05", Vector3.ZERO, Vector3.ZERO, "R5"],
	"CP-BOSS": ["ACCESS", Vector3.ZERO, Vector3(0,0,1.5), "R6"]
}
const FIELDS := ["version","config","kind","checkpoint","room","spawn","hp","max_hp",
	"energy","seed","world","missions","completed"]
const COMBAT_ROOMS := ["T1","T2","R1","R2","R3","R4","R5","R6","B"]


static func validate(s: Dictionary) -> bool:
	var branch := is_same(s.get("version"),BRANCH_VERSION) and is_same(s.get("config"),BRANCH_CONFIG)
	if s.size() != FIELDS.size() + (2 if branch else 0) or not s.has_all(FIELDS):
		return false
	if branch and s.get("inherited_capacity") not in ["none","cleansed","claimed"]:
		return false
	if branch and not s.get("inherited_timed_guard") is bool:
		return false
	if not branch and (not is_same(s.version, VERSION) or not is_same(s.config, CONFIG)):
		return false
	if not s.kind is String or s.kind not in ["checkpoint","completed"]:
		return false
	if not s.checkpoint is String or not POINTS.has(s.checkpoint) or not s.seed is int:
		return false
	var point: Array = POINTS[s.checkpoint]
	if not is_same(s.room,point[0]) or not s.spawn is Vector3 or s.spawn != point[2]:
		return false
	if not s.hp is int or not s.max_hp is int or s.max_hp not in [5,6] or s.hp < 1 or s.hp > s.max_hp:
		return false
	if typeof(s.energy) not in [TYPE_FLOAT,TYPE_INT] or s.energy < 0 or s.energy > T.ENERGY_MAX or not is_finite(s.energy):
		return false
	if not s.completed is bool or s.completed != (s.kind == "completed") or (s.completed and s.checkpoint != "CP-BOSS"):
		return false
	if not s.world is Dictionary or not s.missions is Dictionary:
		return false
	if branch:
		var guard = s.missions.get("R5",{})
		if not guard is Dictionary or s.inherited_timed_guard != is_same(guard.get("reason"),"guard_completed"):
			return false
	if s.world.size() != 6 or not s.world.has_all(["version","zones","terminals","spent","checkpoints","story_complete"]):
		return false
	if not is_same(s.world.version,1) or not s.world.zones is Dictionary:
		return false
	for row in s.world.zones.values():
		if not row is Dictionary or row.size() != 2 or not row.has_all(["infected","remaining"]):
			return false
	var grid := World.new()
	if not grid.restore(s.world) or not s.world.story_complete or grid.function_state(s.checkpoint) != "active":
		return false
	if grid.infected("B.ROOT") == s.completed or (s.max_hp == 6) != s.world.spent.has("Capacity"):
		return false
	if s.completed:
		for id: String in grid.zones:
			if grid.infected(id) or not grid.remaining(id).is_empty():
				return false
	if s.world.spent.has("Capacity") and grid.infected("REST.F"):
		return false
	if branch:
		var side_cleared := grid.room_terminal("R5-S") == "success"
		var claimed: bool = s.world.spent.has("Capacity")
		if s.inherited_capacity == "claimed" and not claimed:
			return false
		if s.inherited_capacity != "none" and grid.infected("REST.F"):
			return false
		if not side_cleared:
			if claimed and s.inherited_capacity != "claimed":
				return false
			# The existing completed overlay releases B.ROOT and cleans all
			# anchors, including an unvisited branch, without paying a reward.
			if not s.completed and not grid.infected("REST.F") and s.inherited_capacity == "none":
				return false
	for id: String in World.Config.UPSTREAM:
		if s.world.spent.has(id) and (grid.infected(World.Config.FUNCTIONS[id][2]) or grid.room_terminal(World.Config.UPSTREAM[id]) != "success"):
			return false
	# A valid overlay contains a prefix of the four decisions; the newest
	# one is exactly the checkpoint named on the envelope.
	var reached := false
	for id: String in POINTS:
		var state := grid.function_state(id)
		if reached:
			if state != "ready":
				return false
			continue
		var upstream: String = POINTS[id][3]
		if state == "ready" or (upstream != "" and grid.room_terminal(upstream) != "success"):
			return false
		reached = id == s.checkpoint
	if not s.completed and (s.energy != T.ENERGY_MAX or (s.checkpoint in ["CP-01","CP-BOSS"] and s.hp != s.max_hp)):
		return false
	if not s.completed and s.checkpoint in ["CP-02","CP-03"] and s.hp < 3:
		return false
	var last_room: int = {"CP-01":1,"CP-02":4,"CP-03":6,"CP-BOSS":7}[s.checkpoint]
	for room in s.world.terminals:
		if room == "R5-S" and branch and last_room >= COMBAT_ROOMS.find("R5") and s.world.terminals[room] == "success":
			continue
		if room not in COMBAT_ROOMS or COMBAT_ROOMS.find(room) > last_room or s.world.terminals[room] != "success":
			return false
	for index in range(2,last_room+1):
		if grid.room_terminal(COMBAT_ROOMS[index]) != "success":
			return false
	if s.world.terminals.size() != s.missions.size():
		return false
	for room in s.missions:
		if not s.world.terminals.has(room) or (room not in COMBAT_ROOMS and not (branch and room == "R5-S")):
			return false
		if not _valid_mission(room,s.missions[room],grid,branch):
			return false
	return true


static func _valid_mission(room: String, data: Variant, grid: World, branch: bool) -> bool:
	if not data is Dictionary or not is_same(data.get("d04"), "A") or not is_same(data.get("status"), "success"):
		return false
	var wave_guard: bool = branch and room == "R5" and is_same(data.get("reason"),"guard_waves_completed")
	var waves := wave_guard or room == "R5-S"
	var fields := 12 + (2 if waves else 0) + int(wave_guard)
	if data.size() != fields or not data.has_all(["room","status","reason","terminal_at","deadline_left","spread_left","period","d04","node_first","integrity","sealed","required"]):
		return false
	# A checkpoint exists in a safe space. P3 has no authored encounter
	# deployment. Completed rosters need no living actor reconstructed.
	# Future active entity identities require a versioned deployment catalogue.
	var reason := "guard_waves_completed" if wave_guard else ("guard_completed" if room == "R5" else "goals_completed")
	if not data.required is Array or not data.required.is_empty() or not is_same(data.room,room) or not is_same(data.reason,reason):
		return false
	if waves:
		var count := 3 if wave_guard else 2
		if not is_same(data.get("wave_total"),count) or not is_same(data.get("wave_index"),count) or not is_same(data.sealed,true):
			return false
		if data.deadline_left != -1.0 or data.spread_left != -1.0:
			return false
	if wave_guard:
		if typeof(data.get("guard_started_at")) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(data.guard_started_at) or data.guard_started_at < 0.0:
			return false
		if typeof(data.terminal_at) not in [TYPE_FLOAT,TYPE_INT] or data.terminal_at <= data.guard_started_at:
			return false
	var task := Mission.new(room,grid)
	if not task.restore_state(data,0.0,{}) or task.terminal_at < 0 or task.integrity == 0 or not task.purification_goal_met():
		return false
	if wave_guard:
		return true
	if room == "R5":
		return is_equal_approx(task.terminal_at,Mission.GUARD_DURATION) and data.deadline_left == 0.0 and data.spread_left == -1.0
	return task.roster_sealed and task.integrity == 6 and data.deadline_left == -1.0 and (room == "R3" or data.spread_left == -1.0)
