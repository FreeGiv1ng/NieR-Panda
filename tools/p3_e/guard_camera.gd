extends SceneTree

# Fixed-input D05 camera control. Four renders per pose isolate the player's
# visible pixel contribution in the presence and absence of the same guardian.
const World := preload("res://scripts/world/infection_world.gd")
const View := preload("res://scripts/world/infection_view.gd")
const Factory := preload("res://scripts/world/world_room.gd")
const Spec := preload("res://scripts/world/room_spec.gd")
const OUTPUT := "res://docs/evidence/p3-e/grid/"
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(1920,1080)
	root.msaa_3d = Viewport.MSAA_4X
	for blocked in [false,true]:
		var spec := Spec.new()
		spec.card = &"R5"
		var room := Factory.create(spec)
		root.add_child(room)
		var guard := View.new()
		room.add_child(guard)
		guard.setup(World.new(),"R5")
		guard.set_guard_blocking(blocked)
		var player = room.get_node("Cleaner")
		player.set_physics_process(false)
		player.set_replay_enabled(true)
		# Identical prepared initial pose; all subsequent positions result from
		# real continuous movement. Start beyond the node relative to the camera.
		player.position = Vector3(0,0,2)
		for i in 3:
			await physics_frame
		for step in 31:
			player.set_replay_input(Vector2.DOWN,Vector2.ZERO,false)
			player.advance_motion(1.0/60.0, step/60.0)
			guard.sync(step/60.0,6,"",player.position,true)
			await physics_frame
			if step in [13,19,30]:
				await _sample_pose(room,guard,player,blocked,step)
		room.free()
	print(JSON.stringify({"failed":failures,"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"msaa":root.msaa_3d,"window":root.size}))
	quit(int(failures!=0))


func _take_frame() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _sample_pose(room: Node3D, view: View, player, blocked: bool, step: int) -> void:
	var candidate := "B" if blocked else "A"
	var guardian: Node3D = view.functions["R5"]
	var model: Node3D = player.get_node("Model")
	var camera: Camera3D = room.get_node("Camera3D")
	var center := camera.unproject_position(player.global_position + Vector3.UP*0.6)
	var crop := Rect2i(Vector2i(center)-Vector2i(65,65),Vector2i(130,130))
	var both := await _take_frame()
	if both == null:
		failures += 1
		return
	if step == 19:
		var result := both.save_png(OUTPUT+"D05-%s.png"%candidate)
		failures += int(result!=OK)
	model.visible = false
	var guardian_only := await _take_frame()
	guardian.visible = false
	var base := await _take_frame()
	model.visible = true
	var player_only := await _take_frame()
	guardian.visible = true
	var silhouette := 0
	var visible_with_guard := 0
	for x in range(crop.position.x,crop.end.x):
		for y in range(crop.position.y,crop.end.y):
			if _different(base.get_pixel(x,y),player_only.get_pixel(x,y)):
				silhouette += 1
				if _different(guardian_only.get_pixel(x,y),both.get_pixel(x,y)):
					visible_with_guard += 1
	failures += int(silhouette == 0)
	print(JSON.stringify({"candidate":candidate,"step":step+1,"position":player.position,"view_center_px":center,
		"crop":crop,"baseline_player_pixels":silhouette,"player_pixels_with_guard":visible_with_guard,
		"visible_ratio":float(visible_with_guard)/maxi(1,silhouette)}))


func _different(a: Color, b: Color) -> bool:
	return maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))) >= 8.0/255.0
