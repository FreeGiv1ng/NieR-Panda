extends SceneTree

# Paired CPU microbenchmark. Bullet eligibility is the sole switched input.
# Spawn, fingerprinting, reporting, room creation and import sit outside the timer.
const World := preload("res://scripts/combat/combat_world.gd")
const Energy := preload("res://scripts/combat/shared_energy.gd")
const STEP := 1.0/60.0
const TICKS := 90
const WAVES := 3
const PAIRS := 4
var snapshot: FileAccess
var expected := {}
var all_times := {}
var cases := []
var valid := true
var enters := 0
var payouts := 0
var journal := 0

func _initialize() -> void:
	run.call_deferred()

func quantiles(values: Array) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	return {"samples":sorted.size(),"total_us":sorted.reduce(func(a,b):return a+b,0),
		"p50_us":sorted[ceili(.50*sorted.size())-1],"p95_us":sorted[ceili(.95*sorted.size())-1],
		"p99_us":sorted[ceili(.99*sorted.size())-1]}

func sample(label: String, population: int, near_lanes: int, enabled: bool, pair: int) -> void:
	var key := "%s_%s" % [label, str(enabled)]
	var times: Array = []
	var world := World.new()
	root.add_child(world)
	world.resources = Energy.new(1,1)
	world.resources.energy = 40
	enters = 0
	payouts = 0
	journal = 0
	world.resolved.connect(func(e):
		if e.type=="graze_enter":
			enters+=1
		elif e.type=="graze_reward":
			payouts+=1)
	world.resources.recorded.connect(func(_row):journal+=1)
	var traces := PackedInt64Array()
	var total_queries := 0
	for wave in WAVES:
		for i in TICKS:
			var tick := wave*TICKS+i
			var now := tick*STEP
			var theta := now*1.7
			var a := Vector3(.5*sin(theta),0,.05*cos(theta))
			var b := Vector3(.5*sin((now+STEP)*1.7),0,.05*cos((now+STEP)*1.7))
			if i==0:
				for lane in population:
					var side := 1 if lane%2==0 else -1
					var z := (1.04 + .04*(lane%8)) if lane<near_lanes else (2.7+.04*(lane%16))
					var birth := Vector3(-side*(2.6+.025*(lane%5)),.58,z)
					world.spawn_shot("y" if lane%3 else "n",birth,Vector3.RIGHT*side,now,5,1,(TICKS-1.5)*STEP,enabled)
			var path := [{"t0":0.0,"t1":1.0,"from":a,"to":b}]
			var before := Time.get_ticks_usec()
			world.step(now,STEP,path)
			var usec := Time.get_ticks_usec()-before
			# Hash identical physical observations (excluding eligibility/economics)
			# independently of node identity and wall-clock timing.
			var state := [tick,a,b,world.hp]
			for s: Dictionary in world.shots.values():
				state.append([s.id,s.kind,s.born,s.speed,s.pos])
			var fingerprint := hash(state)
			traces.append(fingerprint)
			times.append(usec)
			total_queries+=world.last_graze_queries
			if pair>=0:
				snapshot.store_csv_line(PackedStringArray([label,pair,enabled,tick,world.shots.size(),fingerprint,
					world.last_graze_queries,enters,payouts,journal,usec]))
	if not expected.has(label):
		expected[label]=traces
	var same: bool = traces==expected[label]
	valid = valid and same and world.hp==5 and payouts==(near_lanes*WAVES if enabled else 0)
	if pair>=0:
		if not all_times.has(key):
			all_times[key]=[]
		all_times[key].append_array(times)
		cases.append({"label":label,"pair":pair,"graze_allowed":enabled,"population":population,"near_lanes":near_lanes,
			"graze_queries":total_queries,"enters":enters,"rewards":payouts,"resource_rows":journal,
			"same_physical_trace":same,"hp":world.hp,"time":quantiles(times)})
	world.free()

func run() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	snapshot = FileAccess.open(dir+"/ticks.csv",FileAccess.WRITE)
	snapshot.store_line("workload,pair,graze_allowed,tick,live,physical_hash,graze_queries,cumulative_entries,cumulative_rewards,cumulative_resource_rows,step_us")
	for cfg: Array in [["reference",32,4],["high_density",80,64]]:
		for warm_enabled: bool in [false,true]:
			sample(cfg[0],cfg[1],cfg[2],warm_enabled,-1)
		for pair in PAIRS:
			for mode in 2:
				sample(cfg[0],cfg[1],cfg[2],bool((pair+mode)%2),pair)
	snapshot.close()
	var stats := {}
	for key in all_times:
		stats[key]=quantiles(all_times[key])
	var report:=FileAccess.open(dir+"/results.json",FileAccess.WRITE)
	report.store_line(JSON.stringify({"engine":Engine.get_version_info().string,"cpu":OS.get_processor_name(),
		"physics_hz":60,"headless":true,"valid":valid,"cases":cases,"pooled":stats},"  ",true,true))
	report.close()
	print("P3-D matched graze eligibility: ",cases.size()," samples of ",TICKS*WAVES," steps. Valid: ",valid)
	quit(0 if valid else 1)
