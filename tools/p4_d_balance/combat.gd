extends "res://tools/p4_d/combat.gd"

const ADDITIONS := ["R4.WestGun","R4.EastGun","R4.WestChaser","R4.EastChaser"]

func clear_additions(at: float) -> void:
	for id: String in ADDITIONS:
		hit(id,at)

func activation_and_priority() -> void:
	for offset: float in [-0.001,0.0,0.001]:
		if not begin("seven source versus birth "+str(offset)): return
		clear_additions(0.001)
		step(160)
		hit(SRC,2.7+offset,5)
		hit(CORE,2.7015,5)
		hit(GUN,2.702)
		step(4)
		var born := int(offset>0)
		check(s.deployment.room_count==born and s.mission.required.size()==7+born
			and event_count("cancelled")==1-born,"only actual birth changes seven-actor roster")
		if born: hit(COPY1,s.logic_seconds+0.001)
		step(3)
		check(s.mission.status=="success" and s.deployment.pending.is_empty(),"complete real required identities")
	for offset: float in [-0.00001,0.0,0.00001]:
		for reverse_order: bool in [false,true]:
			if not begin("seven protector %s reverse %s"%[offset,reverse_order],reverse_order): return
			if reverse_order: hit(GUN,0.005+offset)
			hit(CORE,0.005,5)
			if not reverse_order: hit(GUN,0.005+offset)
			clear_additions(0.005)
			step(2)
			check(event_count("unprotect")==1 and s.combat.targets[GUN].hp==int(offset<0)
				and ADDITIONS.all(func(id): return s.combat.targets[id].hp==0),"protection timing with independent additional arrows")
	if not begin("lethal versus final seven"): return
	clear_additions(0.005)
	hit(CORE,0.005,5)
	hit(SRC,0.005,5)
	hit(GUN,0.005)
	s.combat.spawn_shot("n",s.room.get_node("Cleaner").position,Vector3.RIGHT,0.005,0,5)
	step(2)
	check(s.combat.hp==0 and s.mission.status=="failure" and s.mission.reason=="player_dead"
		and not s.mission.gate_open(),"real lethal contact wins simultaneous final seven")

func safe_birth() -> void:
	if not begin("new formation G1 lost during warning"): return
	clear_additions(0.001)
	step(109)
	var d = s.deployment
	check(d.pending[COPY1].point==G1 and d.room_count==0 and s.mission.required.size()==7,
		"G1 fully warned with no budget or roster charge")
	s.room.get_node("Cleaner").position = G1
	step(54)
	check(event_count("point_lost")==1 and d.room_count==0 and d.pending[COPY1].point==G2
		and is_equal_approx(d.pending[COPY1].due,3.6),"G2 requires fresh full warning")
	step(54)
	check(s.combat.targets[COPY1].hp==1 and s.mission.required.size()==8
		and d.room_count==1 and first_event("activated",COPY1).point==G2,"actual alternative birth charged once")

func run() -> void:
	var dest := OS.get_cmdline_user_args()[0]
	trace = FileAccess.open(dest.path_join("events.jsonl"),FileAccess.WRITE)
	activation_and_priority()
	safe_birth()
	s.stop()
	s.free()
	trace.close()
	var f := FileAccess.open(dest.path_join("results.json"),FileAccess.WRITE)
	f.store_line(JSON.stringify({"engine":Engine.get_version_info().string,"checks":checks,"failed":failures},"  ",true,true))
	f.close()
	print("R4 balance checks=",checks.size()," failures=",failures)
	quit(int(failures>0))
