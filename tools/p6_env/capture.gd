extends "res://tools/p5_wave2/route.gd"

# Post-draw reads only. Both versions use fixed 60 Hz and a new isolated slot.
const CLIPS := {
	"T2-battle":[[40,280,"a"]],
	"R1-battle":[[275,589,"b"]], "R1-clear":[[0,74,"b2"]],
	"R3-battle":[[164,314,"b3"]],
	"R5-battle":[[249,563,"c"]], "R5-clear":[[0,76,"c2"]],
	"B-battle3":[[200,500,"d"],[1680,1780,"d2"]], "B-victory":[[0,146,"e"]]
}
var spans := {}
var view_samples := {}
var movie := false
var track := []
var last_key := ""
var started := 0
var view_events := []
var readings := {}


func _capture(label: String) -> void:
	if label == "02-settings":
		root.position = Vector2i(6000,4000)
	_captures[label] = true
	await RenderingServer.frame_post_draw


func _record_draw() -> void:
	if not is_instance_valid(s) or not s.active() or frames < 2:
		return
	var card := str(s.card)
	var phase := str(flow.phase)
	var key := card + "-" + phase
	if card == "B" and phase == "battle" and s.boss != null:
		key += str(s.boss.phase)
	if key != last_key:
		view_events.append([frames,steps,key])
		print("frame ",frames," ",steps," ",key)
		started = frames
		last_key = key
	var tick := frames - started
	if movie and s.room.relief.values.has(card):
		var art = s.room.relief
		var mat: ShaderMaterial = art.panels[card]
		var v: Vector2 = art.values[card]
		var row := [stepify_value(v.x),stepify_value(v.y),mat.get_shader_parameter("integrity"),
				mat.get_shader_parameter("drive"),stepify_value(mat.get_shader_parameter("restored"))]
		if not readings.has(key):
			readings[key] = []
		if readings[key].is_empty() or readings[key].back()[1] != row:
			readings[key].append([frames,row])
	var shot := ""
	if phase == "battle" and tick in [18,70,132,224,340,480]:
		shot = key + "-" + str(tick)
	elif phase == "clear" and tick in [6,45,95]:
		shot = key + "-" + str(tick)
	elif phase in ["passage","boundary","boss_intro","prepare"] and tick == 12:
		shot = key
	elif phase == "victory" and tick in [10,65,121]:
		shot = key + "-" + str(tick)
	if card == "B" and s.boss != null and not s.boss.scan_origins.is_empty() and not view_samples.has("B-lock"):
		shot = "B-lock"
	if not shot.is_empty() and not view_samples.has(shot):
		var cam: Camera3D = s.room.camera
		view_samples[shot] = [frames,steps,s.logic_seconds,cam.global_transform,cam.fov,pos(),
			s.combat.hp,s.combat.shots.size(),s.grid.revision]
		var snap := root.get_texture().get_image()
		snap.save_png(folder.path_join(shot+".png"))
	if movie and frames % 2 == 0:
		for part: Array in CLIPS.get(key,[]):
			if tick >= part[0] and tick < part[1]:
				var name: String = part[2]
				var n: int = spans.get(name,0)
				if n >= int((part[1]-part[0])/2): continue
				spans[name] = n+1
				root.get_texture().get_image().save_jpg(folder.path_join("%s-%04d.jpg"%[name,n]),0.96)
				track.append([name,n,frames,key,tick])


func stepify_value(value: Variant) -> float:
	return snappedf(value,0.05) if value != null else 0.0


func play() -> bool:
	movie = OS.get_cmdline_user_args().has("movie")
	var ok := await super.play()
	RenderingServer.frame_post_draw.disconnect(_record_draw)
	var report := {"view_samples":view_samples,"events":view_events,"clips":spans,"track":track,
			"readings":readings}
	FileAccess.open(folder.path_join("views.json"),FileAccess.WRITE).store_line(JSON.stringify(encode(report),"  "))
	return ok
