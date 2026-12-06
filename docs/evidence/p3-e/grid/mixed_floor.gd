extends SceneTree

# Standalone review probe. --path selects the clean project being measured.
const Session := preload("res://scripts/core/game_session.gd")
const Spec := preload("res://scripts/world/room_spec.gd")
const Grid := preload("res://scripts/world/infection_world.gd")
const Config := preload("res://scripts/world/infection_config.gd")
const DT := 1.0 / 60.0
var failures := 0
var rows := []

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var grid := Grid.new()
	var layout := Config.REGIONS.duplicate(true)
	for key in ["DuplicateDamage", "IceA", "IceB"]:
		layout.append(["R2." + key, Vector2i(-4,0), 5, Grid.DAMAGE if key == "DuplicateDamage" else Grid.INERTIA])
	var valid := grid.configure(layout,Config.CHILDREN)
	var spec := Spec.new()
	spec.card = "R2"
	var session := Session.new()
	root.add_child(session)
	if not valid or not session.start(spec,42,grid):
		quit(2)
		return
	session.set_physics_process(false)
	var p = session.room.get_node("Cleaner")
	p.position = Vector3(-4,0,0)
	p.set_replay_enabled(true)
	for i in 4:
		await physics_frame
		var move := Vector2.ZERO if i == 3 else Vector2.RIGHT
		var aim: Vector2 = session.room.camera.unproject_position(p.position + Vector3.RIGHT * 4)
		p.set_replay_input(move,aim,true,false,false,i==2)
		session._physics_process(DT)
		var expected: float = [0.36, 0.72, 1.52, 1.52 - 56.0 * DT][i]
		var ok: bool = absf(p.velocity.x-expected)<0.00001 and session.combat.hp==4 and grid.floor_at("R2",p.position)==(3 if i<2 else 0)
		failures += int(not ok)
		rows.append({"step":i+1,"seconds":session.logic_seconds,"hp":session.combat.hp,"energy":session.resources.energy,
			"x":p.position.x,"vx":p.velocity.x,"expected_vx":expected,"scale":p.response_scale,
			"mask":grid.floor_at("R2",p.position),"ok":ok})
	session.free()
	print(JSON.stringify({"checks":rows,"failures":failures},"",true,true))
	quit(int(failures>0))
