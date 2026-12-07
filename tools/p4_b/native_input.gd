extends SceneTree

# Observe input in the ordinary startup scene. The companion sends messages
# to this instance's Windows client, never through the replay input port.
var campaign: Node
var folder := ""
var observed := []
var ticks := 0


func _initialize() -> void:
	start.call_deferred()


func start() -> void:
	folder = OS.get_cmdline_user_args()[0]
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	campaign = scene.instantiate()
	root.add_child(campaign)
	campaign.session.resources.recorded.connect(func(row): observed.append([row.kind, row.get("reason", "")]))
	await physics_frame
	await physics_frame
	var session = campaign.session
	var target: Vector3 = session.combat.targets["T1.N01"].pose.origin
	var aim: Vector2 = root.get_final_transform() * session.room.camera.unproject_position(target)
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, root.get_window_id())
	print("P4B_WINDOW ", JSON.stringify([hwnd, roundi(aim.x), roundi(aim.y)]))
	var paused := false
	var resumed := false
	var max_x := 0.0
	var min_z := 4.0
	var received := false
	for i in 650:
		await physics_frame
		var player: Node = session.room.get_node("Cleaner")
		max_x = maxf(max_x, player.position.x)
		min_z = minf(min_z, player.position.z)
		paused = paused or campaign.ui.page == "pause" and session.suspended
		if paused and campaign.ui.page.is_empty() and not session.suspended:
			resumed = true
		received = observed.any(func(r): return r[0] == "dash")
		if resumed and received and session.mission.status == "success":
			break
	var report := {"window": DisplayServer.get_name(), "mission": session.mission.status,
		"resources": observed, "max_x": max_x, "min_z": min_z, "pause_opened": paused,
		"control_resumed": resumed, "dash_received": received, "target_hp":session.combat.targets["T1.N01"].hp}
	var file := FileAccess.open(folder.path_join("engine-input.json"), FileAccess.WRITE)
	file.store_line(JSON.stringify(report,"  ",true,true))
	file.close()
	campaign.free()
	quit(int(not (resumed and received and report.target_hp == 0 and max_x > 0.1)))
