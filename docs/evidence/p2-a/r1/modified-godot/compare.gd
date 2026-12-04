extends SceneTree

const BEFORE = "res://before.glb"
const AFTER = "res://after.glb"
var failures: Array[String] = []


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, reason: String) -> void:
    if not ok:
        failures.append(reason)
        push_error(reason)


func inspect_model(stage: Node3D, source: String, position: Vector3):
    var prefab := load(source) as PackedScene
    if not prefab:
        check(false, "Unable to load " + source)
        return null
    var model := prefab.instantiate() as Node3D
    stage.add_child(model)
    model.position = position
    var parts := model.find_children("*", "MeshInstance3D", true, false)
    if parts.size() != 1:
        check(false, "Expected one mesh in " + source)
        return null
    var part := parts[0] as MeshInstance3D
    var mesh := part.mesh
    if mesh == null or mesh.get_surface_count() != 1:
        check(false, "Expected one surface in " + source)
        return null
    var material := part.get_active_material(0) as BaseMaterial3D
    if material == null:
        check(false, "Missing PBR material in " + source)
        return null
    var relative := model.global_transform.affine_inverse() * part.global_transform
    var bounds := relative * mesh.get_aabb()
    var arrays := mesh.surface_get_arrays(0)
    var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    check(relative.is_equal_approx(Transform3D.IDENTITY), source + " expected identity transform")
    check(bounds.position.distance_to(Vector3(-0.5,0,-0.5)) < 0.001 and bounds.size.distance_to(Vector3.ONE) < 0.001, source + " outside source dimensions")
    check(part.name == "Cube_Bevel" and verts.size() == normals.size() and indices.size() == 564, source + " expected original bevel topology")
    print(source, " part=", part.name, " vertices=", verts.size(), " indices=", indices.size(), " bounds=", bounds)
    print("material=", material.resource_name, " albedo=", material.albedo_color, " roughness=", material.roughness, " metallic=", material.metallic)
    return {"vertices": verts, "normals": normals, "indices": indices, "material": material}


func run() -> void:
    root.msaa_3d = Viewport.MSAA_4X
    var stage := (load("res://studio.tscn") as PackedScene).instantiate() as Node3D
    root.add_child(stage)
    var before = inspect_model(stage, BEFORE, Vector3(.87,0,.69))
    var after = inspect_model(stage, AFTER, Vector3(-.87,0,-.69))
    if before != null and after != null:
        for key in ["vertices","normals","indices"]:
            check(before[key] == after[key], "geometry changed: " + key)
        var mat_a := before["material"] as BaseMaterial3D
        var mat_b := after["material"] as BaseMaterial3D
        check(absf(mat_a.roughness-.68)<.01 and absf(mat_b.roughness-.32)<.01, "roughness pair")
        var a := mat_a.albedo_color
        var b := mat_b.albedo_color
        check(minf(minf(a.r,a.g),a.b) > .7, "baseline white")
        check(mat_a.resource_name == "Ceramic_White" and mat_b.resource_name == "R1_Teal", "material names")
        var target := Color(.04,.53,.28,1).linear_to_srgb()
        check(maxf(maxf(absf(b.r-target.r),absf(b.g-target.g)),absf(b.b-target.b)) < .005, "imported color")
        check(mat_a.metallic < .01 and mat_b.metallic < .01, "metallic")
    check(RenderingServer.get_current_rendering_method() == "forward_plus", "expected Forward+")
    check(DisplayServer.get_name() != "headless", "expected graphical viewport")
    print("renderer=", RenderingServer.get_current_rendering_method(), " driver=", RenderingServer.get_current_rendering_driver_name(), " adapter=", RenderingServer.get_video_adapter_name(), " viewport=", root.size, " msaa_3d=", root.msaa_3d)
    for i in 6:
        await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    check(frame != null and not frame.is_empty(), "empty framebuffer")
    if frame != null and not frame.is_empty():
        check(frame.save_png(OS.get_cmdline_user_args()[0]) == OK, "PNG write failed")
    print("R1 comparison failures=", failures.size())
    quit(0 if failures.is_empty() else 1)
