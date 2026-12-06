extends SceneTree

const MAIN := preload("res://main.tscn")
const STEP := 1.0/60.0
var checks := {}


func _initialize() -> void:
	run.call_deferred()


func tick(session, move: Vector2, down: bool) -> void:
	var actor = session.room.get_node("Cleaner")
	var pixel: Vector2 = session.room.camera.unproject_position(actor.global_position+Vector3.LEFT*3)
	actor.set_replay_input(move,pixel,true,false,false,down)
	session._physics_process(STEP)


func run() -> void:
	var game := MAIN.instantiate()
	root.add_child(game)
	var session = game.session
	session.set_physics_process(false)
	var actor = session.room.get_node("Cleaner")
	actor.set_replay_enabled(true)
	var origin: Vector3 = actor.global_position
	checks.no_idle_field = not session.room.has_node("ReleaseField")
	tick(session,Vector2.RIGHT,true)
	var disk: MeshInstance3D = session.room.get_node("ReleaseField")
	var capture := {"origin":origin,"position":disk.global_position,"size":disk.mesh.size}
	var initial: float = disk.material_override.get_shader_parameter("strength")
	checks.full_field_on_release = disk.global_position.distance_to(origin+Vector3.UP*.048)<1e-6 and disk.mesh.size==Vector2(9,9) and initial==1.0
	for i in 6:
		tick(session,Vector2.RIGHT,false)
		await process_frame
	var faded: float = disk.material_override.get_shader_parameter("strength")
	capture.faded_strength = faded
	checks.stationary_during_movement = disk.global_position==capture.position and actor.global_position.distance_to(origin)>.1
	checks.fades = 0.0<faded and faded<initial
	var old: WeakRef = weakref(disk)
	for i in 20:
		await process_frame
	checks.freed_after_fade = old.get_ref()==null
	tick(session,Vector2.ZERO,true)
	checks.cooldown_refusal_has_no_field = not session.room.has_node("ReleaseField")
	session.reset_for_test()
	session.set_physics_process(false)
	session.room.get_node("Cleaner").set_replay_enabled(true)
	tick(session,Vector2.ZERO,true)
	var renewed: WeakRef = weakref(session.room.get_node("ReleaseField"))
	checks.attached_to_new_generation = renewed.get_ref()!=null
	session.reset_for_test()
	checks.reset_releases_early = renewed.get_ref()==null and not session.room.has_node("ReleaseField")
	var file := FileAccess.open(OS.get_cmdline_user_args()[0]+"/results.json",FileAccess.WRITE)
	file.store_line(JSON.stringify({"checks":checks,"capture":capture},"  ",true,true))
	file.close()
	game.free()
	print("P3D release field: ",checks)
	quit(1 if checks.values().has(false) else 0)
