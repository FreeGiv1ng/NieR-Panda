extends SceneTree

const ROOM = preload("res://scenes/visual_tests/p2_b/inspection.tscn")
var room
var rows := []
var failures := []
var focus_events := []
var sizes := []
var hwnd := 0


func _initialize() -> void:
	run.call_deferred()


func settle(frames := 5) -> void:
	for i in range(frames):
		await process_frame


func array2(v: Variant) -> Array:
	return [v.x, v.y]


func check(label: String, ok: bool) -> void:
	if not ok:
		failures.append(label)


func send(point: Vector2, pressed: bool, motion := false) -> void:
	if motion:
		var move := InputEventMouseMotion.new()
		move.position = point
		root.push_input(move, true)
	else:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		root.push_input(click, true)


func inspect_size(label: String) -> void:
	var rect: Rect2 = room.content_rect
	var far: Vector2 = rect.position + rect.size.round() - Vector2.ONE
	var mid := rect.get_center().floor()
	var points := [mid,rect.position,Vector2(far.x,rect.position.y),far,Vector2(rect.position.x,far.y),Vector2(mid.x,rect.position.y),Vector2(mid.x,far.y),Vector2(rect.position.x,mid.y),Vector2(far.x,mid.y)]
	var extra := Vector2.ZERO
	if rect.position.x>0:
		extra = Vector2(rect.position.x-1,mid.y)
	elif rect.position.y>0:
		extra = Vector2(mid.x,rect.position.y-1)
	else:
		extra = Vector2(-1,mid.y)
	points.append(extra)
	check(label+" 16:9",absf(rect.size.aspect()-16.0/9.0)<0.0001)
	for i in range(points.size()):
		var point: Vector2 = points[i]
		var count: int = room.accepted_clicks
		var old = room.last_valid_xz
		var mapped: Dictionary = room.map_pointer(point)
		send(point,false,true)
		send(point,true)
		send(point,false)
		var expect := i<points.size()-1
		var good: bool = room.focused and ((mapped.xz!=null)==expect) and room.accepted_clicks==count+int(expect)
		var error_px: Variant = null
		if expect and mapped.xz!=null:
			var world := Vector3(mapped.xz[0],0,mapped.xz[1])
			error_px = room.room.camera.unproject_position(world).distance_to(Vector2(mapped.content_xy[0],mapped.content_xy[1]))
			good = good and error_px<0.02 and room.last_valid_xz==mapped.xz
		else:
			good = good and room.last_valid_xz==old
		check(label+" pixel "+str(point),good)
		rows.append({"layout":label,"client":array2(root.size),"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"xy":array2(point),"xz":mapped.xz,"last_before":old,"last_after":room.last_valid_xz,"click_delta":room.accepted_clicks-count,"focus":room.focused,"camera_round_trip_px":error_px,"pass":good})


func run() -> void:
	room = ROOM.instantiate()
	root.add_child(room)
	root.focus_entered.connect(func(): focus_events.append(["entered",Time.get_ticks_msec()]))
	root.focus_exited.connect(func(): focus_events.append(["exited",Time.get_ticks_msec()]))
	root.size_changed.connect(func(): sizes.append({"ms":Time.get_ticks_msec(),"client":array2(root.size)}))
	hwnd = DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	root.grab_focus()
	await settle(12)
	for client in [Vector2i(1920,1080),Vector2i(1721,721),Vector2i(960,720)]:
		root.size=client
		await settle()
		check("requested client "+str(client),root.size==client)
		inspect_size(str(client))
	for t in range(32):
		root.size = Vector2i(960 + t*14,720 - t*3)
		await process_frame
	await settle()
	inspect_size("continuous resize end")
	check("continuous size events",sizes.size()>=15)
	root.mode = Window.MODE_FULLSCREEN
	await settle(15)
	check("fullscreen",root.mode==Window.MODE_FULLSCREEN)
	inspect_size("fullscreen")
	root.mode=Window.MODE_WINDOWED
	await settle(10)
	root.size=Vector2i(1200,900)
	await settle()
	# Focus an actual second native window owned by this test; wait for OS confirmation.
	root.gui_embed_subwindows = false
	var peer := Window.new()
	peer.title = "P2-F input focus target"
	peer.size = Vector2i(300,120)
	peer.transient = false
	peer.visible = false
	root.add_child(peer)
	var clicks: int = room.accepted_clicks
	peer.show()
	peer.grab_focus()
	for i in range(120):
		await process_frame
		if not root.has_focus() and not room.focused and peer.has_focus():
			break
	var unfocused: bool = not root.has_focus() and not room.focused and peer.has_focus()
	var old = room.last_valid_xz
	send(Vector2(500,400),true)
	send(Vector2(500,400),false)
	check("unfocused rejects synthetic inputs",unfocused and room.accepted_clicks==clicks and old==room.last_valid_xz)
	peer.hide()
	peer.queue_free()
	root.grab_focus()
	await settle(15)
	check("focus recovery",room.focused and root.has_focus())
	inspect_size("window restored")
	# The parent drives addressed Win32 mouse messages during this window.
	var native_before: int = room.accepted_clicks
	print("F4_READY ",hwnd)
	await create_timer(3.0).timeout
	var native_delta: int = room.accepted_clicks-native_before
	check("Win32 two posted clicks: one accepted",native_delta==1)
	var final_count: int = room.accepted_clicks
	for i in range(4):
		root.mode=Window.MODE_FULLSCREEN
		await settle(2)
		root.mode=Window.MODE_WINDOWED
		await settle(2)
	await settle(6)
	check("rapid switching has no residual click",room.accepted_clicks==final_count and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var screen := root.current_screen
	print("F4_RESULT ",JSON.stringify({"driver":DisplayServer.get_name(),"dpi_engine":DisplayServer.screen_get_dpi(screen),"display":array2(DisplayServer.screen_get_size(screen)),"sizes":sizes,"focus_events":focus_events,"rows":rows,"win32_click_delta":native_delta,"failures":failures}))
	room.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
