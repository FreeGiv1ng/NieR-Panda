extends SceneTree

const SCENE := "res://scenes/visual_tests/p2_e/functions/inspection.tscn"
const EXHIBITS := ["gallery", "r1", "repair", "checkpoint", "rest", "r5", "core", "transport", "occlusion"]
# Sample inside each state, allowing both the persistent geometry and local feedback to appear.
const STILLS := {
	"gallery": [0.20], "r1": [0.20, 0.90, 1.73, 2.67],
	"repair": [0.20, 0.88, 1.52, 2.22, 2.95, 3.72],
	"checkpoint": [0.20, 0.88, 2.25, 2.98, 3.75],
	"rest": [0.20, 0.92, 1.66, 2.48, 3.34, 3.92, 4.73],
	"r5": [0.20, 0.68, 1.12, 1.62, 1.99, 2.34, 2.62, 2.90, 3.22, 3.65, 5.02],
	"core": [0.22, 1.00, 1.85], "transport": [0.22, 0.82, 1.54, 2.10, 2.75, 3.47],
	"occlusion": [0.20]}
const FPS := 60
var viewer
var output: String
var errors: Array[String] = []
var report := {"images": {}, "clips": {}, "occlusion_pairs": {}, "fps": FPS}


func _initialize() -> void:
	run.call_deferred()


func render_image() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return viewer.stage.get_texture().get_image()


func save_frame(label: String) -> void:
	var image := await render_image()
	if image.get_size() != Vector2i(1920,1080) or image.save_png(output.path_join(label + ".png")) != OK:
		errors.append("image: " + label)


func screen_point(world: Vector3) -> Array:
	var point: Vector2 = viewer.room.camera.unproject_position(world)
	return [point.x, point.y]


func select(key: String) -> void:
	viewer.select_exhibit(key)
	viewer.set_playing(false)


func still(key: String, index: int, seconds: float) -> void:
	viewer.sample_at(seconds)
	var label := "%s-%02d" % [key, index]
	await save_frame(label)
	var entities := {}
	for id in viewer.entities:
		var entity: Node3D = viewer.entities[id]
		var pos := entity.global_position
		entities[id] = {"xyz":[pos.x, pos.y, pos.z], "pixel":screen_point(pos)}
	var cleaner: Node3D = viewer.cleaner
	var camera: Camera3D = viewer.room.camera
	var eye := camera.global_position
	report.images[label] = {"seconds":seconds, "entities":entities, "cleaner_px":screen_point(cleaner.global_position),
		"camera_xyz":[eye.x,eye.y,eye.z], "pitch_deg":camera.rotation_degrees.x, "vertical_fov":camera.fov,
		"viewport":[viewer.stage.size.x,viewer.stage.size.y], "msaa":viewer.stage.msaa_3d,
		"r5_far_corner_px": screen_point(Vector3(6,0,1))}


func occlusion_pairs() -> void:
	select("occlusion")
	viewer.sample_at(0.2)
	for id: String in ["Rear","Front","Wall"]:
		var node: Node3D = viewer.entities[id]
		var original := node.position
		for placement: String in ["probe", "control"]:
			# Same asset and clock. Rear/front controls move laterally clear of the
			# Boss at the same depth. The near-wall control moves inward 1.7 cells.
			node.position = original
			if placement == "control":
				node.position += Vector3(0,0,-1.7) if id == "Wall" else Vector3(-4,0,0)
			var label := "oc-%s-%s" % [id, placement]
			await save_frame(label + "-on")
			node.visible = false
			await save_frame(label + "-off")
			node.visible = true
			report.occlusion_pairs[label] = {"root_px":screen_point(node.global_position), "root_xyz":[node.position.x,node.position.y,node.position.z]}
		node.position = original


func movie(key: String) -> void:
	select(key)
	var count := roundi(float(viewer.duration) * FPS)
	if count < 2:
		errors.append("duration: " + key)
		return
	DirAccess.make_dir_recursive_absolute(output.path_join(key))
	for frame in count:
		viewer.sample_at(frame / float(FPS))
		await save_frame("%s/%04d" % [key, frame])
	report.clips[key] = {"frames":count,"seconds":count/float(FPS),"last_sample_seconds":(count-1)/float(FPS)}


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].is_absolute_path() or DisplayServer.get_name() == "headless":
		push_error("Use a graphics driver and -- <absolute directory> <capture|stills|clips|preview|occlusion|controls>")
		quit(1)
		return
	output = args[0]
	var mode := args[1]
	DirAccess.make_dir_recursive_absolute(output)
	viewer = load(SCENE).instantiate()
	root.add_child(viewer)
	await process_frame
	report.device = RenderingServer.get_video_adapter_name()
	report.renderer = RenderingServer.get_current_rendering_method()
	report.engine = Engine.get_version_info().string
	if mode in ["stills","capture","preview"]:
		for key: String in EXHIBITS:
			select(key)
			for i in STILLS[key].size():
				if mode == "preview" and i > 0:
					break
				await still(key,i,STILLS[key][i])
	if mode in ["stills","occlusion","capture"]:
		await occlusion_pairs()
	if mode in ["clips","capture"]:
		for key: String in ["r1","repair","checkpoint","rest","r5","transport"]:
			await movie(key)
	if mode in ["stills","controls","capture"]:
		select("gallery")
		viewer.sample_at(0.2)
		await render_image()
		var window_image := root.get_texture().get_image()
		if window_image.save_png(output.path_join("controls.png")) != OK:
			errors.append("controls")
	report.errors = errors
	var file := FileAccess.open(output.path_join(mode+".json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(report,"  "))
	file.close()
	viewer.free()
	await process_frame
	quit(int(not errors.is_empty()))
