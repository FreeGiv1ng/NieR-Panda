extends SceneTree

const Core := preload("res://assets/boss/panda_core.tscn")
const View := preload("res://scripts/world/boss_view.gd")


func _initialize() -> void:
	_run.call_deferred()


func _image_hash() -> String:
	for i in 4:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(image.get_data())
	return context.finish().hex_encode()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	root.msaa_3d = Viewport.MSAA_4X
	var camera := Camera3D.new()
	root.add_child(camera)
	var target := Vector3(0, 1.5, 0)
	camera.position = target + Vector3(0, 0, 8).rotated(Vector3.RIGHT, deg_to_rad(-68))
	camera.look_at(target)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-65, -20, 0)
	var model := Core.instantiate()
	root.add_child(model)
	var before := []
	var after := []
	for on in [false, true, false]:
		for i in 3:
			model.set_tip_charge(i, float(on))
		before.append(await _image_hash())
	var view := View.new()
	root.add_child(view)
	view.setup(model)
	for on in [false, true, false]:
		view._set_charging(on)
		after.append(await _image_hash())
	var same: bool = before == after and before[0] != before[1] and before[0] == before[2]
	print(JSON.stringify({"reference":before, "campaign":after, "match":same, "size":str(root.size)}))
	quit(int(not same))
