extends SceneTree

# argv: output JSON, directory containing the original P4-E gen-3 checkpoint.
const Spec := preload("res://scripts/recovery/recovery_space.gd")
const Area := preload("res://scripts/levels/p4_b_space.gd")
const Guard := preload("res://scripts/levels/p4_e_guard.gd")
const World := preload("res://scripts/world/infection_world.gd")
const DT := 1.0/60.0
var report := {"checks":[],"failures":[]}


func _initialize() -> void:
	run.call_deferred()


func check(id: String, pass_: bool, data: Variant) -> void:
	report.checks.append({"id":id,"pass":pass_,"sample":data})
	if not pass_: report.failures.append(id)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var game = load("res://scenes/game/campaign.tscn").instantiate()
	game.slot_directory = args[1]
	root.add_child(game)
	var s = game.session
	var flow = game.flow
	var hud = game.get_node("Vitals")
	var disk: Dictionary = flow.slot_info()
	check("旧二进制 CP-03",disk.get("generation")==3 and disk.get("fingerprint")==
		"48db19888d1d90b3e97bf9854b396d30b90dd3825b3d233e430510b22df6c643",disk.get("fingerprint"))
	if flow.retry():
		var player = s.room.get_node("Cleaner")
		player.set_replay_enabled(true)
		s.set_physics_process(false)
		game.set_physics_process(false)
		for i in 40:
			await physics_frame
			player.set_replay_input(Vector2.DOWN,Vector2(960,540),true,false,false,false)
			s._physics_process(DT)
			flow.advance(DT)
			if s.card==&"R5":
				break
		hud._process(0)
		check("旧成功守护回访保持原始记录，正式 HUD 无倒计时",s.card==&"R5" and s.mission.status=="success"
			and s.mission.reason=="guard_completed" and s.mission.terminal_at==30.0
			and hud._wave==Vector2i.ZERO and hud._tenths==-1,
			{"mission":s.mission.reason,"terminal_at":s.mission.terminal_at,"tenths":hud._tenths,"wave":hud._wave})
	else:
		check("旧档读取",false,flow.last_error)
	var spec:=Spec.new()
	spec.card=&"R5"
	# Independent entry poses; activation and clock installation are production calls.
	var world:=World.new()
	world.set_terminal("R4","success")
	assert(s.replace_room(spec,27,world,5,5,100.0,Vector3(-2,0,6),Area.create(spec)))
	flow.phase="prepare"
	Guard.prepare(s)
	flow.advance(DT)
	hud._process(0)
	check("正式开战 HUD 显示第一波且无计时",flow.phase=="battle" and s.mission.guard_running()
		and hud._wave==Vector2i(1,3) and hud._tenths==-1,{"wave":hud._wave,"tenths":hud._tenths})
	var requested:=args.has("--r5-node-first")
	check("R5 同刻对照独立开关正确转交",s.mission.node_first==requested,
		{"requested":requested,"actual":s.mission.node_first})
	s.side_capacity=false
	assert(s.replace_room(spec,27,World.new(),5,5,100.0,Vector3(-2,0,6),Area.create(spec)))
	var old_started:=Guard.start(s,true,false)
	hud._process(0)
	check("历史 P4-E 时钟试件仍能展示原时限",old_started and hud._wave==Vector2i.ZERO and hud._tenths==300,
		{"wave":hud._wave,"tenths":hud._tenths})
	FileAccess.open(args[0],FileAccess.WRITE).store_line(JSON.stringify(report,"\t",true,true))
	game.free()
	print("R5 HUD ",report.checks.size()," checks ",report.failures)
	quit(int(not report.failures.is_empty()))
