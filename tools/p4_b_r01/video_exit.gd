extends "res://tools/p4_b_r01/camera_samples.gd"

# Render exactly the counterexample from the physics fixture. Save each visible
# frame with its physical tick so off-screen target coordinates remain auditable.
var draw_times := []
var previous_us := -1000000

func frame() -> void:
	var now := Time.get_ticks_usec()
	if now - previous_us < 12000 or tick < 1 or not ses.active():
		return
	previous_us = now
	var image := root.get_texture().get_image()
	var n := draw_times.size()
	if image.save_jpg(folder.path_join("%05d.jpg" % n),.9) != OK:
		errs.append("image write failure")
	draw_times.append([n,now,tick,stage,str(ses.card),str(flow.phase)])

func run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.msaa_3d = Viewport.MSAA_4X
	root.add_child(ses)
	sink = FileAccess.open(folder.path_join("camera.jsonl"),FileAccess.WRITE)
	RenderingServer.frame_post_draw.connect(frame)
	await last_hit_at_exit(LEGS[2],true)
	RenderingServer.frame_post_draw.disconnect(frame)
	assert(ses.card==&"R2" and flow.phase=="battle")
	var data := FileAccess.open(folder.path_join("frames.csv"),FileAccess.WRITE)
	data.store_line("frame,draw_us,physics_step,section,card,phase")
	for row in draw_times:
		data.store_csv_line(PackedStringArray(row))
	var info := FileAccess.open(folder.path_join("recording.json"),FileAccess.WRITE)
	info.store_line(JSON.stringify({"case":tag,"steps":tick,"frames":draw_times.size(),"errors":errs,
		"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"size":[root.size.x,root.size.y],"msaa":root.msaa_3d,"final_card":ses.card,"final_phase":flow.phase},"  "))
	ses.stop()
	ses.free()
	sink.close()
	quit(int(not errs.is_empty()))
