extends SceneTree

const Cards := preload("res://scenes/visual_tests/p2_e/composition/cards.gd")
const Space := preload("res://scenes/visual_tests/p2_e/composition/space.gd")
const Events := preload("res://scenes/visual_tests/p2_e/composition/events.gd")
var checks := {}
var snapshots := {}
var failures: Array[String] = []
var room: Node3D
var space: Space
var reel: Events
var id := ""


func _initialize() -> void:
	run.call_deferred()


func verify(label: String, value: bool) -> void:
	var name := id+" / "+label
	checks[name] = value
	if not value:
		failures.append(name)


func take(t: float) -> Dictionary:
	space.sample_base(t)
	reel.sample_at(t)
	var shots := {"Y":0,"N":0,"W":0}
	for tr: Dictionary in reel.flights.tracks:
		if tr.actor.visible:
			shots[tr.kind] += 1
	var states := {}
	for actor_id: String in space.actors:
		var actor: Node3D = space.actors[actor_id]
		states[actor_id] = [actor.visible, actor.position.x,actor.position.z]
	var zones := {}
	for zone_id: String in space.regions:
		var node = space.regions[zone_id]
		zones[zone_id] = [node.current_cells.size(), node.anchor_infected]
	var d := {"cue":reel.cue_titles[reel.cue], "seconds": t, "visible_projectiles":shots,
		"actors_visible_x_z":states, "zones_cells_and_anchor":zones}
	if reel.relation:
		d.protected = reel.relation.linked
		d.spawn = reel.relation.spawn_state
	if reel.supply:
		d.guardian = [reel.guard_state,reel.guard_level]
		d.supply = reel.supply.receiving
	return d


func network() -> void:
	take(0.0)
	verify("S active and initial five areas",space.regions.S.anchor_infected and space.regions.size()==6)
	take(0.64)
	verify("peripheral pulse preserves A anchor and reduces cells",space.regions.A.anchor_infected and space.regions.A.current_cells.size()<21)
	take(1.65)
	verify("A recursive pulse restores A and C",space.regions.A.current_cells.is_empty() and space.regions.C.current_cells.is_empty())
	verify("A to C only with real ground packet",reel.last_event.edges==[["A","C"]] and reel.marks.lanes[0].visible)
	take(2.02)
	verify("B peripheral sample preserves its anchor",space.regions.B.anchor_infected and space.regions.B.current_cells.size()<21)
	take(2.57)
	verify("source directly re-infects A/B/C",reel.last_event.edges==[["S","A"],["S","B"],["S","C"]])
	verify("all three original templates restored",space.regions.A.current_cells.size()==21 and space.regions.B.current_cells.size()==21 and space.regions.C.current_cells.size()==13)
	take(3.86)
	verify("source inactive and recursive edges",not space.regions.S.anchor_infected and reel.last_event.edges==[["S","A"],["S","B"],["A","C"]])
	take(5.01)
	verify("inactive source cannot re-infect",reel.last_event.restored.is_empty() and space.regions.A.current_cells.is_empty())
	verify("D and E retain independent anchor",space.regions.D.anchor_infected and space.regions.E.anchor_infected)


func links() -> void:
	take(0.25)
	var link := reel.relation
	verify("actual sphere source",link.source==space.actors["S-V02"] and link.source.visible)
	verify("sole configured target",link.protected_target==space.actors["S-V01" if id=="R6" else "N01"])
	verify("target white and grid only on target",link.shell.visible and link.shell.get_parent()==link.protected_target and link.parts[0].material_override==link.white)
	verify("airborne finite packet",link.clouds.has("connection") and link.clouds.connection.multimesh.visible_instance_count>0)
	take(1.09)
	verify("G1 separate from CLEANER and initial enemies",link.spawn_at.distance_to(space.actors.CLEANER.position)>2.0 and link.spawn_at.distance_to(space.actors["S-V01"].position)>2.0)
	verify("brackets and partial reconstruction precede active",link.actors.bracket.visible and link.spawn_state=="telegraph" and link.masks.spawn.progress>0)
	verify("uses actual preselected card G1",Vector2(link.spawn_at.x,link.spawn_at.z)==Cards.SPAWNS[id].G1)
	take(2.12)
	verify("single N04 and no active bracket",link.child.scene_file_path.ends_with("block_black.tscn") and link.spawn_state=="active" and not link.actors.bracket.visible)
	verify("child remains unprotected",not link.child.is_ancestor_of(link.shell) and link.masks.spawn.progress==0.0)
	take(2.85)
	verify("real source off cancels stream and grid",not link.linked and not link.source.visible and not link.clouds.has("connection") and not link.shell.visible)
	verify("target reverts to original material",link.parts[0].material_override==link.originals[0])
	take(0.0)
	verify("reverse seek re-arms protection",link.linked and link.shell.visible and not link.child.visible)


func guardian() -> void:
	take(0.0)
	verify("first wave only",space.actors.N01.visible and not space.actors.N02.visible and not space.actors.N04.visible)
	take(0.45)
	verify("final wave allowed trio, no middle wave",space.actors.N01.visible and space.actors.N02.visible and space.actors.N04.visible and not space.actors.has("N01-late"))
	verify("later card slots",space.actors.N02.position==Vector3(7,0,-5) and space.actors.N04.position==Vector3(-7,0,-5))
	verify("six local segments with two left in late sample",space.actors.Guardian.segments.size()==6 and space.actors.Guardian.integrity==2)
	var before := take(1.615)
	verify("approach has both white and Y",before.visible_projectiles.W>0 and before.visible_projectiles.Y>0)
	take(1.63)
	verify("interception has local chips and no node damage",reel.intercept.multimesh.visible_instance_count>0 and reel.guard_level==2)
	var d := take(2.51)
	verify("hit, low state and supply in combat",reel.guard_level==1 and reel.guard_state=="low" and reel.impact.multimesh.visible_instance_count>0 and d.supply)
	verify("representative pursuer faces player",(-space.actors.N04.global_basis.z).dot(space.actors.N04.position.direction_to(space.actors.CLEANER.position))>0.99)
	take(3.53)
	verify("destroyed removes field; player retained",not reel.supply.active and not reel.supply.receiving and reel.guard_level==0 and space.actors.CLEANER.visible)
	take(4.39)
	verify("independent success case restores three segments",reel.guard_level==3 and reel.supply.receiving)
	take(4.88)
	verify("success withdraws receiver and field",not reel.supply.field.visible and not reel.supply.receiver.visible and reel.guard_state=="stable")


func projectile_groups() -> void:
	var summary := {}
	for tr: Dictionary in reel.flights.tracks:
		if tr.emitter not in ["N03","N03-R"]:
			continue
		var key := "%s-%.2f" % [tr.emitter,tr.born]
		if not summary.has(key):
			summary[key] = []
		summary[key].append(tr.kind)
	for key: String in summary:
		var types: Array = summary[key]
		if key.begins_with("N03-R"):
			verify(key+" four directions and attribute pattern",types==(["Y","N","Y","N"] if id=="R6" else ["Y","Y","Y","Y"]))
		else:
			verify(key+" mixed even ring",types.size()==16 and types.count("Y")==8 and types.count("N")==8 and types[1]=="N")


func run() -> void:
	for key: String in ["R3","R4","R5","R6"]:
		id = key
		room = Cards.make_room(id)
		root.add_child(room)
		space = Space.new()
		room.add_child(space)
		space.configure(id)
		reel = Events.new()
		room.add_child(reel)
		reel.configure(id,space)
		var recorded := []
		for start: float in reel.cue_times:
			recorded.append(take(start+0.1))
		snapshots[id]=recorded
		match id:
			"R3": network()
			"R4","R6": links()
			"R5": guardian()
		projectile_groups()
		var ref := take(1.12)
		for i in 3:
			take(reel.duration)
			take(0.0)
			verify("reverse / replay %d restores displayed sample" % i,take(1.12)==ref)
		room.free()
	await process_frame
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var out := FileAccess.open(args[0],FileAccess.WRITE)
		out.store_line(JSON.stringify({"pass":failures.is_empty(),"count":checks.size(),"failures":failures,
				"checks":checks,"event_samples":snapshots}, "  "))
		out.close()
	print("composition events: ", checks.size(), " checks, failures ", failures)
	quit(int(not failures.is_empty()))
