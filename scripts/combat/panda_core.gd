extends RefCounted

## The actor owns an authored clock. All physical hits, immunity and terminal
## decisions still go through CombatWorld's absolute-time contact groups.
const T := preload("res://scripts/combat/tuning.gd")
const Catalog := preload("res://scripts/enemies/enemy_catalog.gd")
const CENTER := Vector3(0,0,-2)
const MOUNT := CENTER + Vector3.UP * T.SHOT_HEIGHT
const LEAD := 1.65
const BODY_RADIUS := 1.50
const PROTECTOR := "B.protector"
const POINTS := [Vector3(-8,0,-4),Vector3(-8,0,4),Vector3(0,0,-8)]
const N04_POINTS := [Vector3(8,0,-5),Vector3(9,0,3)]
const PERIODS := [10.0,12.0,12.0]
const MAX_HP := 180
const FLOORS := [126,54,0]
const SCAN_ROUNDS := 11
const SCAN_INTERVAL := 0.032
const SCAN_SPEED := 30.0
const PHASE_ONE := [[1.0,"B01"],[1.45,"B01"],[1.9,"B01"],[4.2,"B02"],[6.4,"B02"]]
const PHASE_TWO := [[1.5,"B04a"],[2.2,"B04b"],[5.5,"B01"],[5.95,"B01"],[6.4,"B01"],[10.5,"B02"]]

var key := "PANDA CORE"
var max_hp := MAX_HP
var phase := 1
var next_fire := INF
var scan_charging := false
var scan_origins: Array[Vector3] = []
var scan_direction := Vector3.FORWARD
var block_foreign_shots := false # D06 uses through-flight. The isolated comparison enables absorption.
var ring_pattern := "YNYN"
var ring_offset_degrees := 0.0
var _session
var _pattern: Array
var _cursor := 0
var _cycle := 0.0
var _fan := Vector3.FORWARD
var _volley := 0
var _ring_round := 0

func start(session) -> void:
	_session = session
	var hit_radius := sqrt(BODY_RADIUS * BODY_RADIUS - pow(BODY_RADIUS - T.SHOT_HEIGHT,2))
	session.combat.add_target(key,CENTER,hit_radius,max_hp)
	session.mission.enroll(key,session.combat.targets)
	var body: Dictionary = session.combat.targets[key]
	body.hp_floor = FLOORS[0]
	session.deployment.changed.connect(_deployed)
	session.combat.resolved.connect(_resolved)
	_set_pattern(PHASE_ONE,session.logic_seconds)
	_event("boss_phase",session.logic_seconds,{"phase":phase,"hp":max_hp})

func shielded() -> bool:
	if phase != 2:
		return false
	var source: Dictionary = _session.combat.targets.get(PROTECTOR,{})
	return source.is_empty() or source.hp > 0

func victory_earned() -> bool:
	return phase == 3 and _session.mission.status == "success" and _session.mission.reason == "core_defeated" and not _session.combat.failed and _session.combat.hp > 0

func _set_pattern(pattern: Array, at: float) -> void:
	_pattern = pattern
	_cursor = 0
	_ring_round = 0
	_cycle = at
	next_fire = at + float(pattern[0][0])

func _deployed(e: Dictionary) -> void:
	if e.type != "activated" or e.key != PROTECTOR:
		return
	var b: Dictionary = _session.combat.targets[key]
	b.waiting_source = false
	b.protector = PROTECTOR
	b.protection = "boss"
	_set_pattern(PHASE_TWO,e.time)
	for i in 2:
		var id := "B.G%d" % [i+1]
		_session.deployment.request_wave({"key":id,"kind":"N04","required":false,"overrides":{"hp":1}},[N04_POINTS[i]],e.time + [3.0,9.0][i],0.9,2.5,e.time)
	_event("boss_source_active",e.time,{"source":PROTECTOR,"point":e.point})

func _resolved(e: Dictionary) -> void:
	if e.type == "target_death" and e.target == PROTECTOR:
		_session.combat.targets[key].shield_through = _session.combat.group_through
		_event("boss_unshielded",e.time,{"source":PROTECTOR})
	elif e.type == "mission_terminal":
		next_fire = INF
		scan_charging = false
		scan_origins.clear()

## Invoked after a full contact group has settled, never inside a hit receipt.
func settle_phase(at: float) -> bool:
	var body: Dictionary = _session.combat.targets[key]
	if phase == 3 or body.hp > FLOORS[phase-1] or at <= float(body.get("phase_through",-INF)):
		return false
	phase += 1
	body.hp_floor = FLOORS[phase-1]
	body.phase_through = _session.combat.group_through
	next_fire = INF
	if phase == 2:
		body.waiting_source = true
		_session.deployment.request_wave({"key":PROTECTOR,"kind":"S-V02","required":true,"overrides":{"hp":5}},POINTS,at,0.9,INF,at)
	else:
		_session.mission.boss_final = true
		for id in ["B.G1","B.G2"]:
			_session.deployment.cancel(id,at,"phase_ended")
		var pattern := []
		for i in 10:
			pattern.append([0.8+0.3*i,"B03",i])
		pattern.append_array([[5.5,"charge"],[5.8,"lock"]])
		for i in SCAN_ROUNDS:
			pattern.append([7.0 + SCAN_INTERVAL * i,"B05"])
		pattern.append([10.5,"B02"])
		_set_pattern(pattern,at)
	_event("boss_phase",at,{"phase":phase,"hp":body.hp})
	return true

func can_emit(after: int) -> bool:
	return after > FLOORS[phase-1]

func _heading(point: Vector3) -> Vector3:
	var offset := point - CENTER
	offset.y = 0
	return Vector3.BACK if offset.is_zero_approx() else offset.normalized()

func volley_plan(_at: float, player: Vector3) -> Array[Dictionary]:
	var event: Array = _pattern[_cursor]
	var module: String = event[1]
	var plan: Array[Dictionary] = []
	match module:
		"B01":
			_add(plan,"y",_heading(player))
		"B02","B03":
			var count := 20 if module == "B02" else 4
			var ring := module == "B02"
			var angle := deg_to_rad(ring_offset_degrees*_ring_round if ring else 45.0*0.3*event[2])
			for i in count:
				var kind := Catalog.bullet_kind(ring_pattern if ring else "YNYN",i,_ring_round)
				_add(plan,kind,Vector3.BACK.rotated(Vector3.UP,angle+TAU*i/count))
		"B04a","B04b":
			var first := module == "B04a"
			var heading := _heading(player) if first else _fan
			for angle in ([-40,-20,0,20,40] if first else [-30,-10,10,30]):
				_add(plan,"y",heading.rotated(Vector3.UP,deg_to_rad(angle)))
		"B05":
			for i in scan_origins.size():
				plan.append({"kind":"n" if i == 1 else "y","dir":scan_direction,"origin":scan_origins[i],"speed":SCAN_SPEED,"slot":i})
	return plan

func _add(plan: Array[Dictionary], kind: String, direction: Vector3) -> void:
	plan.append({"kind":kind,"dir":direction,"origin":MOUNT + direction*LEAD,"speed":5.0,"slot":plan.size()})

func fire(at: float, player: Vector3) -> void:
	if not is_finite(next_fire) or absf(at-next_fire)>T.TIME_EPS or _session.mission.status!="active":
		return
	var module: String = _pattern[_cursor][1]
	if module == "B04a":
		_fan = _heading(player)
	elif module == "charge":
		scan_charging = true
	elif module == "lock":
		scan_charging = false
		scan_direction = _heading(player)
		var side := scan_direction.rotated(Vector3.UP,PI/2)
		scan_origins.clear()
		for lane in [-1,0,1]:
			scan_origins.append(MOUNT + scan_direction*LEAD + side*(1.8*lane))
	var ids := []
	for s in volley_plan(at,player):
		var id: int = _session.combat.spawn_shot(s.kind,s.origin,s.dir,at,s.speed)
		if id > 0:
			var b: Dictionary = _session.combat.shots[id]
			b.source_key = key
			b.volley = _volley
			b.slot = s.slot
			ids.append(id)
	_event("boss_action",at,{"phase":phase,"module":module,"cycle":_cycle,"index":_cursor,"shots":ids,"paths":scan_origins.duplicate(),"direction":scan_direction})
	if module == "B05" and _pattern[_cursor+1][1] != "B05":
		scan_charging = false
		scan_origins.clear()
	_volley += 1
	if module == "B02":
		_ring_round += 1
	_cursor += 1
	if _cursor == _pattern.size():
		_cursor = 0
		_cycle += PERIODS[phase-1]
	next_fire = _cycle + float(_pattern[_cursor][0])

func _event(type: String, at: float, fields: Dictionary) -> void:
	fields.merge({"type":type,"time":at})
	_session.combat.resolved.emit(fields)
