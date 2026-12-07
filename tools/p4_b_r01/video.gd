extends "res://tools/p4_b/route.gd"

# Record the live game's own Windows swapchain source after draw. Keep host
# desktop and unrelated windows out of the archive. Performance is a separate run.
var filming := false
var section := ""
var samples: Array = []
var timeline: Array = []
var last_us := -1000000

func draw_frame() -> void:
	if not filming:
		return
	var now := Time.get_ticks_usec()
	if now-last_us < 24000:
		return
	last_us = now
	var img := root.get_texture().get_image()
	var n := samples.size()
	var err := img.save_jpg(folder.path_join("%05d.jpg" % n), 0.90)
	if err != OK:
		push_error("window readback failed")
		quit(3)
	samples.append([n, now, steps, section, str(s.card), pos().x, pos().y])

func segment(label: String, count: int, movement: Vector2, dash := false, firing := false) -> void:
	section = label
	var p = s.room.get_node("Cleaner")
	for i in count:
		var pointer := Vector2(1150,375)
		p.set_replay_input(movement,pointer,true,firing,dash and i == 0)
		timeline.append([steps,label,movement.x,movement.y,pointer.x,pointer.y,firing,dash and i == 0])
		await physics_frame
		steps += 1
		observe_room()

func save_csv(path: String, columns: String, rows: Array) -> void:
	var data := FileAccess.open(folder.path_join(path),FileAccess.WRITE)
	data.store_line(columns)
	for row in rows:
		data.store_csv_line(PackedStringArray(row))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	slot = args[1]
	await physics_frame
	campaign = load("res://scenes/game/campaign.tscn").instantiate()
	campaign.slot_directory = slot
	root.add_child(campaign)
	s = campaign.session
	flow = campaign.flow
	ui = campaign.ui
	observe_room()
	var sequence := args[2]
	var ok := false
	var expected_card := "T2"
	var expected_phase := "battle"
	RenderingServer.frame_post_draw.connect(draw_frame)
	if sequence == "video":
		await wait_battle("T1")
		await resolve_enemies()
		await idle(10)
		ok = await walk(Vector2(0,-3.7))
		filming = true
		await segment("T1 ready",24,Vector2.ZERO)
		await segment("walk and aim",36,Vector2.UP,false,true)
		await segment("release movement",28,Vector2.ZERO)
		await segment("reverse",25,Vector2.DOWN)
		await segment("walk forward",17,Vector2.UP)
		await segment("dash forward",20,Vector2.UP,true)
		await segment("return from preparation",33,Vector2.DOWN)
		await segment("forward to T2",70,Vector2.UP)
		await segment("T2 framing",27,Vector2.ZERO)
	elif sequence == "story":
		await wait_battle("T1")
		await resolve_enemies()
		await wait_battle("T2")
		await resolve_enemies()
		await idle(5)
		ok = await walk(Vector2(0,-19.5))
		filming = true
		await segment("T2 exit",18,Vector2.ZERO)
		await segment("approach story",52,Vector2.UP)
		await segment("dash toward story",17,Vector2.UP,true)
		await segment("enter story",45,Vector2.UP)
		await segment("story framing",90,Vector2.ZERO)
		expected_card = "STORY"
		expected_phase = "story"
	elif sequence in ["data","bay"]:
		ok = await teaching() and await checkpoint() and await transfer() and await r1(false)
		if sequence == "data":
			ok = ok and await walk(Vector2(0,-5))
			filming = true
			await segment("R1 exit",45,Vector2.UP)
			await segment("dash into repair passage",13,Vector2.UP,true)
			await segment("release near bay",20,Vector2.ZERO)
			await segment("reverse at bay",18,Vector2.DOWN)
			await segment("walk into R2",92,Vector2.UP)
			await segment("R2 framing",25,Vector2.ZERO)
			expected_card = "R2"
		else:
			ok = ok and await r2("zero") and await walk(Vector2(0,-28.2))
			filming = true
			await segment("R2 exit",35,Vector2.UP)
			await segment("approach H-02",23,Vector2.UP)
			await segment("side bay",24,Vector2.LEFT)
			await segment("stop at H-02",20,Vector2.ZERO)
			await segment("back to corridor",24,Vector2.RIGHT)
			await segment("return to R2",83,Vector2.DOWN)
			await segment("rest",40,Vector2.ZERO)
			expected_card = "R2"
			expected_phase = "clear"
	filming = false
	var last_card := str(s.card)
	var last_phase_saved := str(flow.phase)
	RenderingServer.frame_post_draw.disconnect(draw_frame)
	save_csv("frames.csv","frame,draw_us,physics_step,section,card,sector_x,sector_z",samples)
	save_csv("controls.csv","physics_step,section,move_x,move_z,pointer_x,pointer_y,fire,dash",timeline)
	var data := FileAccess.open(folder.path_join("recording.json"),FileAccess.WRITE)
	data.store_line(JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"msaa":root.msaa_3d,"size":[root.size.x,root.size.y],"display":DisplayServer.get_name(),
		"engine":Engine.get_version_info().string,"frames":samples.size(),"sequence":sequence,"controls":timeline.size(),
		"route_to_start":ok,"final_card":last_card,"final_phase":last_phase_saved,
		"registered_shots":abilities.get("shot",0),"registered_dash":abilities.get("dash",0)}, "  "))
	campaign.free()
	quit(int(not ok or last_card!=expected_card or last_phase_saved!=expected_phase or samples.size()<30))
