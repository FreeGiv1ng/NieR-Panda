extends SceneTree

# Independent physical trajectories run through the real collision scheduler,
# resources, projectile views and lifecycle. No display-frame callback drives TOI.
const W := preload("res://scripts/combat/combat_world.gd")
const E := preload("res://scripts/combat/shared_energy.gd")
const T := preload("res://scripts/combat/tuning.gd")
const OUTER := 1.5425
const INNER := 0.7425
var w: W
var energy: E
var current: Dictionary
var cases: Array = []
var assertions: Array = []
var fails := 0

func _initialize() -> void:
	run.call_deferred()

func fresh(label: String, balance: float = 50) -> void:
	if w:
		w.free()
	w = W.new()
	root.add_child(w)
	energy = E.new(1,cases.size()+1)
	energy.energy = balance
	w.resources = energy
	current = {"case":label,"events":[],"ledger":[],"steps":[]}
	cases.append(current)
	w.resolved.connect(func(e): current.events.append(e.duplicate(true)))
	energy.recorded.connect(func(row): current.ledger.append(row.duplicate(true)))

func ck(label: String, ok: bool) -> void:
	assertions.append({"case":current.case,"check":label,"ok":ok})
	if not ok:
		fails += 1
		printerr(current.case," / ",label)

func all_events(kind: String) -> Array:
	return current.events.filter(func(e):return e.type==kind)

func at_x(x: float, z: float=0) -> Vector3:
	return Vector3(x,0,z)

func orb(kind: String, x: float, z: float, speed: float=0, born: float=0,
		life: float=4.8, graze_allowed: bool=true, damage: int=1) -> int:
	return w.spawn_shot(kind,Vector3(x,.58,z),Vector3.RIGHT,born,speed,damage,life,graze_allowed)

func segment(a: Vector3,b: Vector3,t0: float=0,t1: float=1) -> Dictionary:
	return {"from":a,"to":b,"t0":t0,"t1":t1}

func tick(start:float, dt:float, path: Array=[]) -> void:
	if path.is_empty():
		path = [segment(Vector3.ZERO,Vector3.ZERO)]
	w.step(start,dt,path)
	var states := []
	for s: Dictionary in w.shots.values():
		states.append({"id":s.id,"position":s.pos,"graze":s.graze_state})
	current.steps.append({"at":start,"dt":dt,"path":path,"shots_after":states,"hp":w.hp,
		"energy":energy.energy,"graze_queries":w.last_graze_queries,"hurt_until":w.protected_until if is_finite(w.protected_until) else -1.0,
		"dash_from":w.dash_from if is_finite(w.dash_from) else -1.0,"dash_until":w.dash_until if is_finite(w.dash_until) else -1.0})

func reasons(kind: String) -> Array:
	return all_events(kind).map(func(e):return e.reason)

func crossing() -> void:
	var offset := 1.0
	var chord := sqrt(OUTER*OUTER-offset*offset)
	for kind: String in ["y","n"]:
		fresh("both crossings in one step "+kind)
		orb(kind,-2.5,offset,300)
		tick(0,1.0/60.0)
		var ent := all_events("graze_enter")
		var paid := all_events("graze_reward")
		ck("independent quadratic entry/leave seconds",ent.size()==1 and paid.size()==1 and absf(ent[0].time-(2.5-chord)/300.0)<1e-7 and absf(paid[0].time-(2.5+chord)/300.0)<1e-7)
		ck("one ordinary reward; no damage",w.hp==5 and energy.energy>55 and w.shots[1].graze_state=="rewarded")
	for z: float in [OUTER,OUTER+.0001]:
		fresh("touch / outer bias "+str(z))
		orb("n",-2.5,z,300)
		tick(0,1.0/60.0)
		ck("inclusive outer contact and true exterior",all_events("graze_reward").size()==(1 if z==OUTER else 0))
	fresh("birth and held inside; return at boundary")
	orb("n",0,0)
	tick(0,.03,[segment(at_x(1),at_x(OUTER))])
	tick(.03,.03,[segment(at_x(OUTER),at_x(1))])
	ck("one initial qualification, no payout at reversal",all_events("graze_enter").size()==1 and all_events("graze_reward").is_empty())
	tick(.06,.03,[segment(at_x(1),at_x(3))])
	tick(.09,.03,[segment(at_x(3),at_x(1))])
	tick(.12,.03,[segment(at_x(1),at_x(3))])
	ck("first proven exterior only despite re-entry",all_events("graze_reward").size()==1 and w.shots[1].graze_state=="rewarded")
	fresh("outer-only passage on wall-slide shaped two-segment player path")
	orb("y",0,0)
	var path := [segment(at_x(-2,1.1),at_x(0,1.1),0,.4),segment(at_x(0,1.1),at_x(0,3),.4,1)]
	tick(0,.05,path)
	var t_leave := .05*(.4+.6*(OUTER-1.1)/1.9)
	ck("piecewise leave follows second segment",all_events("graze_reward").size()==1 and absf(all_events("graze_reward")[0].time-t_leave)<1e-7)
	fresh("special disabled")
	orb("y",-2.5,1,300,0,4.8,false)
	tick(0,.02)
	ck("special tag suppresses qualification",all_events("graze_enter").is_empty() and w.shots[1].graze_state=="disabled")
	fresh("opposed player and orb velocities")
	orb("n",-1.5,1,5)
	tick(0,.22,[segment(at_x(1),at_x(-3.4))])
	var entered := all_events("graze_enter")
	var left := all_events("graze_reward")
	ck("20 vs 5 actual relative-speed chord",entered.size()==1 and left.size()==1 and absf(entered[0].time-(2.5-chord)/25)<1e-7 and absf(left[0].time-(2.5+chord)/25)<1e-7)

func hazards() -> void:
	for early: float in [0.3,2.0]:
		fresh("retained lethal vs new dash at group seam "+str(early),24)
		var boundary := 1.0/60.0
		orb("n",-(INNER+64*(boundary-early*T.TIME_EPS)),0,64,0,4.8,true,5)
		tick(0,boundary)
		var frontier := w.settled_until(boundary)
		ck("natural ledger cannot pass pending/dead frontier",frontier<boundary and absf(boundary-frontier-early*T.TIME_EPS)<1e-8)
		w.settle_before_requests(boundary)
		if not w.failed and energy.request("dash",boundary):
			w.dash_from=boundary
			w.dash_until=boundary+.18
		tick(boundary,boundary)
		var costs: Array=current.ledger.filter(func(row):return row.kind=="dash" and row.accepted)
		ck("same group protects; earlier established death bars payment",w.hp==5 and costs.size()==1 if early<1 else w.failed and costs.is_empty())
	for condition: String in ["actual","immune_hurt","partial_outer","wholly_immune","begins_while_passing"]:
		fresh(condition)
		var z := .50 if condition in ["actual","immune_hurt"] else 1.0
		orb("n",-2.5,z,300)
		if condition in ["immune_hurt","wholly_immune"]:
			w.dash_from = 0
			w.dash_until = .018
		elif condition == "partial_outer":
			w.protected_until = .008
		elif condition == "begins_while_passing":
			w.dash_from = .008
			w.dash_until = .018
		tick(0,.02)
		var reject := reasons("graze_rejected")
		match condition:
			"actual":
				ck("actual hurt cancels eligibility",w.hp==4 and reject==["player_hit"])
			"immune_hurt":
				ck("real hurt-area immune contact cancels eligibility",w.hp==5 and reject==["immune_contact"])
			"wholly_immune":
				ck("fully invulnerable outer-only passage has no reward",reject==["fully_immune_pass"])
			_:
				ck("partially protected outer-only passage remains safe",all_events("graze_reward").size()==1 and reject.is_empty())
	fresh("protection/dash adjacent union at open boundary")
	orb("n",0,0)
	w.protected_until=.01
	tick(0,.01)
	w.settle_before_requests(.01)
	w.dash_from=.01
	w.dash_until=.19
	tick(.01,.20)
	var damages := all_events("damage")
	ck("contact resumes at exact double dash endpoint",damages.size()==1 and absf(damages[0].time-.19)<1e-12)
	fresh("lethal committed before later ability/shot")
	orb("n",-(INNER+10*.02),0,10,0,4.8,true,5)
	tick(0,.02)
	w.settle_before_requests(.03)
	var permit_calls := []
	var shot := w.spawn_paid_player(at_x(0),Vector3.RIGHT,.03,func():permit_calls.append(1);return energy.request("shot",.03))
	w.request_pulse(.03,Vector3.ZERO)
	tick(.03,.02)
	ck("lethal source closed before later request",w.failed and absf(w.failed_at-.02)<2e-7 and shot==0 and permit_calls.is_empty() and all_events("pulse").is_empty())

func pulses() -> void:
	fresh("P3-E circle / actual orb radius")
	ck("point, finite radius and exterior",W.pulse_contains(at_x(2),at_x(6.5)) and not W.pulse_contains(at_x(2),at_x(6.5001)) and W.pulse_contains(at_x(2),at_x(6.9425),.4425))
	orb("y",4.9425,0)
	orb("y",4.9427,0)
	orb("n",1.2,0)
	orb("y",4.2,0,0,.03)
	var excluded := orb("y",4.2,0)
	w.shots[excluded].interceptable=false
	w.walls=[{"id":"thin divider","polygon":PackedVector2Array([Vector2(2,-1),Vector2(2.02,-1),Vector2(2.02,1),Vector2(2,1)])}]
	w.request_pulse(.01,Vector3.ZERO)
	tick(0,.02)
	var emitted := all_events("pulse")
	ck("wall-independent tangent, N, future birth, exempt Y, outward bias",emitted.size()==1 and emitted[0].cleared_ids==[1] and w.shots.keys()==[2,3,4,5])
	for lead: float in [-.00001,0.0,.00001]:
		for reverse: bool in [false,true]:
			fresh("pulse vs hurt "+str(lead)+" reverse "+str(reverse))
			if reverse:
				w.request_pulse(.01+lead,Vector3.ZERO)
			orb("y",-(INNER+20*.01),0,20)
			if not reverse:
				w.request_pulse(.01+lead,Vector3.ZERO)
			tick(0,.02)
			ck("clear before/equal actual damage, late pulse sees exit",w.hp==(5 if lead<=0 else 4) and reasons("exit")==(["pulse"] if lead<=0 else ["player_hit"]))
	for reverse: bool in [false,true]:
		fresh("real cancel shares instant with pulse and hurt; reverse IDs "+str(reverse))
		var y := 0
		if not reverse:
			y = orb("y",-(INNER+20*.01),0,20)
		var white := w.spawn_paid_player(Vector3(-.5,.58,0),Vector3.RIGHT,.01,func():return energy.request("shot",.01))
		if reverse:
			y = orb("y",-(INNER+20*.01),0,20)
		w.request_pulse(.01,Vector3.ZERO)
		tick(0,.02)
		ck("single Y exit; same-time pulse wins one-to-one overlap",w.hp==5 and not w.shots.has(y) and w.shots.has(white) and reasons("exit")==["pulse"])
	fresh("cross-step pending Y danger")
	orb("y",-(INNER+20*.01),0,20)
	tick(0,.01)
	ck("boundary contact still pending",w.hp==5)
	w.settle_before_requests(.01)
	w.request_pulse(.01,Vector3.ZERO)
	tick(.01,.01)
	ck("same-instant new pulse clears prior pending Y",w.hp==5 and reasons("exit")==["pulse"])

func exits_and_economy() -> void:
	for reason: String in ["lifetime","wall","pulse","cancel","session_exit","failure"]:
		fresh("incomplete passage "+reason)
		var speed := 2.0 if reason=="wall" else 0.0
		orb("y",0,1,speed,0,.009 if reason=="lifetime" else 4.8)
		if reason=="pulse":
			w.request_pulse(.009,Vector3.ZERO)
		elif reason=="cancel":
			w.spawn_paid_player(Vector3(0,.58,1),Vector3.RIGHT,.009,func():return true)
		elif reason=="failure":
			orb("n",0,0,0,.009,4.8,true,5)
		elif reason=="wall":
			w.walls=[{"id":"fixture","polygon":PackedVector2Array([Vector2(.46,0),Vector2(.5,0),Vector2(.5,2),Vector2(.46,2)])}]
		tick(0,.02)
		if reason=="session_exit":
			w.clear_combat(reason,.02)
		ck("incomplete exit reason and zero reward",reason in reasons("graze_rejected") and all_events("graze_reward").is_empty())
	var leave := .015
	for lag: float in [-.00001,0.0,.00001]:
		fresh("exit/expiry nearby "+str(lag))
		orb("n",0,0,0,0,leave+lag)
		# Player exits along +X at a known time, starting inside outer but outside hurt.
		tick(0,.03,[segment(at_x(OUTER-.3),at_x(OUTER+.3))])
		ck("expiry vetoes unresolved same-time completion",all_events("graze_reward").size()==(1 if lag>0 else 0))
	for balance: float in [92.0,100.0]:
		fresh("80 independent safe orbs "+str(balance),balance)
		for i in 80:
			orb("y" if i%2==0 else "n",-2.5,1,300)
		tick(0,1.0/60.0)
		var credits: Array=current.ledger.filter(func(r):return r.kind=="graze")
		var actual := 0.0
		var waste := 0.0
		var ids := {}
		for row: Dictionary in credits:
			actual+=row.actual
			waste+=row.overflow
			ids[row.id]=true
		current.economy={"candidates":80,"qualified":all_events("graze_enter").size(),"completed":all_events("graze_reward").size(),
			"rewards":credits.size(),"nominal":5.0*credits.size(),"actual":actual,"overflow":waste}
		ck("all identities paid once, actual+overflow=400",ids.size()==80 and credits.size()==80 and is_equal_approx(actual+waste,400) and energy.energy==100)
		ck("full capacity consumes eligibility / partial final credit",actual==0 if balance==100 else actual>7 and actual<8)
	fresh("open boundary reward after same-time rejected dash",15.2)
	orb("y",0,0)
	tick(0,.01,[segment(at_x(1),at_x(OUTER))])
	w.settle_before_requests(.01)
	var first := energy.request("dash",.01)
	tick(.01,.01,[segment(at_x(OUTER),at_x(2))])
	var second := energy.request("dash",.02)
	ck("failed request not retried, new request funded by single reward",not first and second and all_events("graze_reward").size()==1)
	fresh("zero graze budget control",54)
	var ok := energy.request("dash",0) and energy.request("pulse",0) and energy.request("shot",0)
	energy.advance_to(1.0)
	ck("all three actions paid and positive recharge",ok and absf(energy.energy-10.8)<1e-8 and all_events("graze_reward").is_empty())

func run() -> void:
	crossing()
	hazards()
	pulses()
	exits_and_economy()
	var output := FileAccess.open(OS.get_cmdline_user_args()[0]+"/results.json",FileAccess.WRITE)
	output.store_line(JSON.stringify({"cases":cases,"assertions":assertions,"failures":fails},"  ",true,true))
	output.close()
	w.free()
	print("P3D actual pulse/graze: ",cases.size()," scenarios, ",assertions.size()," assertions, ",fails," failures")
	quit(0 if fails==0 else 1)
