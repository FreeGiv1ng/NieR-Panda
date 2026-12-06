extends RefCounted

const SHIELD := preload("res://assets/models/p2_c/block_shield.tscn")
const Parts := preload("res://scripts/combat/parts.gd")
const T := preload("res://scripts/combat/tuning.gd")
const POSITIONS := [Vector3(3.4,0,-2.1),Vector3(8.7,0,1.5),Vector3(5,0,-6),
	Vector3(3.0,0,3.6),Vector3(1.2,0,-4),Vector3(8.8,0,-4.9)]
const LIVE := [36,72,108]
const SHIELDS := [2,4,6]

var session: Node
var tier: int
var serial := 0
var targets: Array[Node3D] = []


func configure(active_session: Node, level: int) -> void:
	session = active_session
	tier = clampi(level,0,2)
	session.mission.spread_period = 2.0
	session.mission.next_spread = session.logic_seconds + session.mission.spread_period
	for i in SHIELDS[tier]:
		var model := SHIELD.instantiate() as Node3D
		session.room.add_child(model)
		model.position = POSITIONS[i]
		model.rotation.y = i * 0.8
		targets.append(model)
		var key := "rotating_%d" % i
		session.combat.add_parts_target(key, Parts.read_parts(model), model.transform, 200)
		session.mission.enroll(key,session.combat.targets)
	session.mission.seal_roster()


# The session owns the live actors. This fixture never sets player movement,
# aim, HP, resource balance, projectile contacts, or mission terminal state.
func step() -> void:
	if not is_instance_valid(session) or not session.active() or session.mission.status != "active":
		return
	var at: float = session.logic_seconds
	for i in targets.size():
		var key := "rotating_%d" % i
		var model := targets[i]
		model.visible = session.combat.targets[key].hp > 0
		model.rotation.y = (at + 1.0/60.0) * (1.4 + 0.1*i) + i*0.8
		session.combat.targets[key].next_pose = model.transform
	while session.combat.shots.size() < LIVE[tier]:
		var n := serial
		var sign_z := 1 if n % 2 == 0 else -1
		# Two active lanes graze the moving player on either side. The rest
		# criss-cross the R3 files and shield targets throughout the room.
		var x := 5.17 if n%6 == 0 else (7.19 if n%6 == 1 else -8.4+float(n*11%29)*0.40)
		var z := -sign_z*(5.7+float(n*7%11)*0.13)
		var v := Vector3(0 if n%6 < 2 else 0.36*sin(n*1.7),0,sign_z).normalized()
		var id: int = session.combat.spawn_shot("n" if n%3 == 0 else "y",
			Vector3(x,T.SHOT_HEIGHT,z),v,at,4.5+float(n%5)*0.45)
		if id == 0:
			return
		serial += 1
