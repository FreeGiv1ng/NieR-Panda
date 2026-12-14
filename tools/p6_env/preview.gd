extends SceneTree

# Direct art check. Does not load a campaign, UI, profile or checkpoint.
# --headless checks all sectors. With a display pass -- <output-dir> [card].
const Space := preload("res://scripts/levels/p4_b_space.gd")
const Frame := preload("res://scripts/recovery/recovery_space.gd")
const Grid := preload("res://scripts/world/infection_world.gd")
const Mission := preload("res://scripts/combat/room_mission.gd")
var failures := []
var checks := 0
var folder := ""


func _initialize() -> void:
	run.call_deferred()


func verify(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failures.append(label)


func snapshot(label: String) -> void:
	if folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_png(folder.path_join(label+".png")) == OK,label)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() != "headless" and not args.is_empty():
		folder = args[0]
		DirAccess.make_dir_recursive_absolute(folder)
	var cards := ["T2","R1","R3","R5","R5-S","ACCESS","B"]
	if args.size() > 1:
		cards = [args[1]]
	for card: String in cards:
		var spec := Frame.new()
		spec.card = StringName(card)
		var space = Space.create(spec)
		root.add_child(space)
		space.camera.current = true
		var camera: Transform3D = space.camera.global_transform
		var art = space.relief
		var grid := Grid.new()
		grid.set_capacity_layout(true)
		var s := {"card":spec.card,"grid":grid,"mission":Mission.new(card,grid),
			"logic_seconds":3.2,"boss":null}
		art.sample(s,6)
		verify(art.get_child_count() == Space.SECTORS[space.sector].rooms.size(),card+" panel count")
		for panel in art.get_children():
			verify(panel is MeshInstance3D and panel.get_child_count() == 0 and
					panel.mesh.get_surface_count() == 1 and panel.get_aabb().end.y < 0.0,panel.name)
		var mat: ShaderMaterial = art.panels[card]
		var stamp = mat.get_shader_parameter("clock_s")
		art.sample(s,6)
		verify(mat.get_shader_parameter("clock_s") == stamp,card+" frozen")
		await snapshot(card)
		match card:
			"R1","R3":
				verify(art.values[card].x == 0.0,card+" dirty")
				grid.pulse(card,Vector3(-4,0,1) if card == "R1" else Vector3(-7,0,-5))
				s.logic_seconds += 1.0
				art.sample(s,6)
				verify(art.values[card].x > 0 and art.values[card].x < 1,card+" partial")
				if card == "R3":
					grid.reinfect()
					s.logic_seconds += 1.0
					art.sample(s,6)
					verify(art.values.R3.x == 0.0,"source restored")
				grid.pulse(card,Vector3.ZERO,12.0)
				s.logic_seconds += 1.0
				art.sample(s,6)
				verify(art.values[card].x == 1 and grid.room_terminal(card) == "active",card+" clean only")
				await snapshot(card+"-clean")
			"R5":
				verify(mat.get_shader_parameter("drive") == 1.0,"guard running")
				s.mission.integrity = 3
				art.sample(s,6)
				verify(mat.get_shader_parameter("integrity") == 0.5,"three pairs")
				await snapshot("R5-damage")
				grid.set_terminal(card,"success")
				s.mission.status = "success"
				s.logic_seconds += 1.0
				art.sample(s,6)
				verify(mat.get_shader_parameter("drive") == 0.0 and art.values.R5.y == 1,"guard ended")
			"B":
				for phase in [1,2,3]:
					s.boss = {"phase":phase}
					art.sample(s,6)
					verify(is_equal_approx(mat.get_shader_parameter("drive"),phase/3.0),"phase "+str(phase))
				space.sample_core_breakdown(1.0)
				art.sample(s,6)
				verify(mat.get_shader_parameter("restored") == 1.0 and grid.infected("B.ROOT"),"visual only")
				await snapshot("B-restored")
		verify(camera == space.camera.global_transform,card+" camera")
		space.free()
	print(JSON.stringify({"cards":cards,"checks":checks,"failures":failures}))
	quit(int(not failures.is_empty()))
