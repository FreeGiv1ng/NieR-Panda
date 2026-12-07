extends "res://tools/p4_b/route.gd"

# Every branch enters through F5, using the campaign's keyboard, screen pointer,
# resource ledger and physical doorways. Positions supplied to walk are sector X/Z.
var route_name := "source"
var battle_at := -1.0
var samples := []
var saw_reinfection := false
var saw_warning := false
var reached := {}
var last_progress := -1

func window_sampler_script() -> Script:
	return preload("res://tools/p4_c/window_sampler.gd")

func link03_arrival() -> bool:
	return check("H-02 passage leads to R3", s.card == &"LINK-03" and flow.phase == "passage"
		and not flow.victory_locked and s.grid.room_terminal("R3") == "active", where())

func resolve_enemies() -> bool:
	if route_name=="load" and s.card in [&"R1",&"R2"]:
		for i in 500:
			if s.combat.hp<5: break
			await tick()
	return await super.resolve_enemies()

func combat_event(event: Dictionary) -> void:
	super.combat_event(event)
	if s.card == &"R3" and event.type == "reinfection":
		saw_reinfection = true
		samples.append(["spread", steps, event])

func record() -> void:
	super.record()
	if s.card != &"R3":
		return
	var m = s.mission
	if flow.phase == "battle" and battle_at < 0:
		battle_at = s.logic_seconds
	var player = s.room.get_node("Cleaner")
	var progress := roundi(m.progress())
	if progress != last_progress:
		samples.append(["progress", steps, s.logic_seconds, progress, live_count(), s.combat.hp, s.resources.energy, pos()])
		last_progress = progress
	reached[progress] = true
	var warning: bool = m.status == "active" and s.grid.source_active("R3") and m.next_spread - s.logic_seconds <= m.spread_warning
	saw_warning = saw_warning or warning
	note("r3_state", {"progress": progress, "deadline":m.next_spread, "warning":warning,
		"active_source":s.grid.source_active("R3"), "anchor_infected": ["A","B","C","D","E","S"].map(func(k): return s.grid.infected("R3."+k)),
		"view_sector_focus_and_depth":s.room._camera_view, "fov":s.room.camera.fov,
		"aim_ground":player.aim_point, "pointer_valid":player.pointer_valid})

func prepare_r3() -> bool:
	if not await walk(Vector2(0,-36.1)): return false
	check("walk into L preparation before deployment", s.card == &"R3" and flow.phase == "prepare" and live_count() == 0
		and not is_finite(s.mission.next_spread), where())
	if route_name == "local":
		await idle(500)
		check("preparation exceeds an entire period without warning or spread", not saw_warning and not saw_reinfection
			and not is_finite(s.mission.next_spread), where())
	if not await walk(Vector2(0,-30.15)): return false
	check("return on foot from R3 preparation to peaceful R2",s.card==&"R2" and flow.phase=="clear" and live_count()==0,where())
	if not await wait_battle("R3"): return false
	var hp_sum := 0
	for target in s.combat.targets.values(): hp_sum += int(target.hp)
	return check("R3 has four necessary actors, eight HP and first full source cycle",live_count()==4 and hp_sum==8
		and s.mission.required.size()==4 and absf(s.mission.next_spread-battle_at-8.0)<0.000001,
		[where(),s.mission.required,hp_sum,s.mission.next_spread,battle_at])

func completed_route(local: bool) -> bool:
	if local:
		# D on the east, E on the west, then A. Circling around the west side
		# keeps the pulse on A outside S's radius even when C is in reach.
		if not await pulse_at(Vector2(6,-42.5)): return false
		if not await pulse_at(Vector2(-6,-43)): return false
		check("D and E are static, both paid by player",s.grid.is_clean("R3","D") and s.grid.is_clean("R3","E"),where())
		if not await pulse_at(Vector2(-8,-51)): return false
		check("A reaches C while S and B remain infected",s.grid.is_clean("R3","A") and s.grid.is_clean("R3","C")
			and s.grid.infected("R3.S") and s.grid.infected("R3.B"),where())
		check("four zones alone cannot finish with enemies alive",s.mission.status=="active" and live_count()>0 and s.mission.progress()==80,where())
		if not await resolve_enemies(): return false
		if s.mission.status=="active" and s.grid.infected("R3.A"):
			if not await pulse_at(Vector2(-8,-51)): return false
	else:
		if not await resolve_enemies(): return false
		check("all four killed first, the infected room remains active",live_count()==0 and s.mission.status=="active" and s.mission.progress()==0,where())
		if not await pulse_at(Vector2(0,-50)): return false
		check("paid source pulse recursively clears three anchors",not s.grid.source_active("R3") and s.mission.progress()==60,where())
		var count_before: int = counts.get("R3/reinfection/",0)
		await idle(495)
		check("paid source removal suppresses subsequent deadlines", counts.get("R3/reinfection/",0)==count_before and s.mission.progress()==60,where())
		if not await pulse_at(Vector2(6,-43)): return false
	await idle(2)
	if not check("R3 alive and successful with four zones, exit actually open",s.mission.status=="success"
			and s.combat.hp>0 and s.mission.progress()==80 and not flow.closed_gates.get("R3",true)
			and s.grid.infected("R3.S")==local and live_count()==0,where()): return false
	var terminal: float = s.mission.terminal_at
	var final_hp: int = s.combat.hp
	await idle(491)
	check("success survives another period with threats stopped",s.mission.status=="success" and s.mission.terminal_at==terminal
		and s.mission.progress()==80 and s.combat.hp==final_hp and s.combat.shots.is_empty() and s.grid.floor_cells("R3",2).is_empty(),where())
	if not await walk(Vector2(0,-54.5)) or not await walk(Vector2(0,-59.8)): return false
	return check("walk to the rest approach, no further portal or victory",flow.phase=="boundary" and not flow.victory_locked
		and not s.grid.access_ready("P-02") and s.grid.room_terminal("R3")=="success",where())

func load_and_retry() -> bool:
	# Retain all four real enemies during an eight-second cycle. Repaint the
	# cleared west region and capture rotating residual rounds during the pause.
	check("both upstream stations actually consumed on this run",
		s.grid.function_state("H-01")=="spent" and s.grid.function_state("H-02")=="spent", where())
	if not await pulse_at(Vector2(6,-42.5)) or not await pulse_at(Vector2(-6,-43)): return false
	if not await pulse_at(Vector2(-8,-51)): return false
	var paid: bool = s.grid.is_clean("R3","A") and s.grid.is_clean("R3","C") and s.grid.infected("R3.S")
	check("west pulse leaves source live under fire",paid,where())
	for i in 650:
		if saw_reinfection or flow.failure_reason()!="": break
		await tick(Vector2.ZERO, s.combat.targets["R3.N04"].point, s.combat.targets["R3.N04"].hp>0)
	check("actual warning and propagation restore west templates under fire",saw_warning and saw_reinfection
		and s.grid.remaining("R3.A").size()==21 and s.grid.remaining("R3.C").size()==13,where())
	# Hold position in the genuine encounter until a lethal hit, then use Retry.
	if not await kill_by_exposure(): return false
	if mode in ["window", "screens"]:
		await idle(3)
		await RenderingServer.frame_post_draw
		check("drawn CP-01 after R3 cleanup", sampler.recovery_drawn, where())
	return check("CP-01 rebuild rolls back R1-R3, both stations and unsaved purification",
		s.card==&"STORY" and s.grid.story_complete() and s.grid.access_ready("P-01") and
		["R1","R2","R3"].all(func(k): return s.grid.room_terminal(k)=="active") and
		["R1.A","R3.A","R3.S","LINK-02.H-01","LINK-03.H-02"].all(func(k): return s.grid.infected(k)) and
		["H-01","H-02"].all(func(k): return s.grid.function_state(k)!="spent"),where())

func play() -> bool:
	var args := OS.get_cmdline_user_args()
	route_name = args[3] if args.size()>3 else mode
	if mode=="readback": return await continue_game()
	if not await teaching() or not await checkpoint() or not await transfer(): return false
	if not await r1(false) or not await r2("zero") or not await prepare_r3(): return false
	scenario = "R3 "+route_name
	var ok := false
	if route_name=="load":
		ok = await load_and_retry()
	else:
		ok = await completed_route(route_name=="local")
	var report := FileAccess.open(folder.path_join("r3.json"),FileAccess.WRITE)
	report.store_line(JSON.stringify(encode({"route":route_name,"activation":battle_at,"timeline":samples,"saw_warning":saw_warning,
		"saw_reinfection":saw_reinfection,"observed_progress":reached.keys(),"end":where(),"result":ok}),"  ",true,true))
	return ok
