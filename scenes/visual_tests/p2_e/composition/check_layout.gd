extends SceneTree

const Cards := preload("res://scenes/visual_tests/p2_e/composition/cards.gd")
const Space := preload("res://scenes/visual_tests/p2_e/composition/space.gd")
# Independent room-card coordinates, checked against instantiated roots and meshes.
const CARD := {
	"T1":[15,13,[0,4],{"N01":[0,-3]}], "T2":[15,13,[0,4],{"N03":[-2,-2],"N01":[4,-3]}],
	"R1":[21,17,[-1,6],{"N02":[0,-1],"A":[-4,1],"B":[5,-3],"C":[-5,-3]}],
	"R2":[21,17,[-1,6],{"N04":[-4,-4],"N04-S":[6,-6]}],
	"R3":[25,21,[0,8],{"N03-R":[-2,-1],"N03":[7,0]}],
	"R4":[21,17,[-1,6],{"S-V01":[-5,-2],"S-V02":[5,-4],"N01":[6,0]}],
	"R5":[21,17,[-2,6],{"N01":[0,-6],"Guardian":[0,4]}],
	"R6":[25,21,[0,8],{"S-V02":[-6,-5],"S-V01":[6,-5],"N03-R":[1,-1]}],
	"B":[29,25,[0,10],{"Boss":[0,-2]}]}
const AREAS := {"R1":[3,15], "R2":[2,50], "R3":[5,81], "R6":[1,21], "B":[2,58]}
const DOMAIN_Z := {"T1":0, "T2":-17, "STORY":-32, "R1":0, "R2":-22, "R3":-46, "REST":-67,
	"R4":0, "R5":-22, "R6":-45, "CORE":0, "B":-22}
const LINKS := [["T1","T2",4], ["T2","STORY",4], ["R1","R2",5], ["R2","R3",5], ["R3","REST",4],
	["R4","R5",5], ["R5","R6",4], ["CORE","B",4]]
const FAMILY := {"N01":"block_black", "N04":"block_black", "N04-S":"block_shield", "N02":"cylinder",
	"N03":"cylinder", "N03-R":"cylinder", "S-V01":"sphere", "S-V02":"sphere", "Boss":"panda_core"}
var checks := []
var failures := []
var samples := {}
var total_areas := 0
var total_cells := 0

func _initialize() -> void:
	run.call_deferred()

func verify(key: String, label: String, ok: bool) -> void:
	checks.append({"room":key,"check":label,"passed":ok})
	if not ok:
		failures.append(key + ": " + label)

func xyz(pos: Vector3) -> Array:
	return [pos.x,pos.y,pos.z]

func bounds(node: Node3D) -> AABB:
	var found := false
	var result := AABB()
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		if mesh.is_visible_in_tree() and mesh.mesh:
			var b := mesh.global_transform * mesh.get_aabb()
			result = b if not found else result.merge(b)
			found = true
	return result

func all_rooms(key: String, room: Node3D, space: Space) -> void:
	var record := {"camera":xyz(room.camera.position), "pitch_deg":room.camera.rotation_degrees.x,
		"fov":room.camera.fov,"actors":{}, "zones":{}}
	for id: String in space.actors:
		var actor: Node3D = space.actors[id]
		var b := bounds(actor)
		record.actors[id] = {"xyz":xyz(actor.global_position),"resource":actor.scene_file_path,
			"visible_mesh_bounds":[xyz(b.position),xyz(b.end)],"functional_kind":actor.kind if actor is Space.Entity else ""}
		verify(key, id + " visible mesh", b.has_volume())
		if FAMILY.has(id):
			verify(key, id + " approved model family", actor.scene_file_path.get_file().get_basename() == FAMILY[id])
		if id in ["N01","N04","N04-S"]:
			var aim: Vector3 = space.actors.Guardian.position if key == "R5" else space.cleaner.position
			verify(key,id+" points at actual target", (-actor.basis.z).dot(actor.position.direction_to(aim)) > 0.999)
	if key not in ["H","CP03"]:
		var floor_mesh: MeshInstance3D = room.get_node("Floor")
		var floor_shape := floor_mesh.global_transform * floor_mesh.get_aabb()
		record.floor_size = [floor_shape.size.x, floor_shape.size.z]
		record.thresholds = []
		for cell: MeshInstance3D in room.get_node("Gates").get_children():
			record.thresholds.append(xyz(cell.position))
			verify(key,cell.name + " gate width & row", absf(cell.position.x)<=1 and
				is_equal_approx(absf(cell.position.z), floor_shape.size.z / 2 + 0.5))
		var missing_side: int = Cards.CLOSED_END.get(key, 0)
		verify(key,"three gate tiles per connected end", record.thresholds.size() == (6 if missing_side==0 else 3))
		for id: String in space.actors:
			var p: Vector3 = space.actors[id].position
			verify(key, id+" centre in room", absf(p.x) < floor_shape.size.x/2 and absf(p.z) < floor_shape.size.z/2)
	if CARD.has(key):
		var expected: Array = CARD[key]
		verify(key,"actual floor", record.floor_size == [float(expected[0]), float(expected[1])])
		var coord: Array = expected[2]
		verify(key,"CLEANER spawn", space.cleaner.position.is_equal_approx(Vector3(coord[0],0,coord[1])))
		for id: String in expected[3]:
			coord = expected[3][id]
			verify(key,id+" room-card root", space.actors[id].global_position == Vector3(coord[0],0,coord[1]))
		var reference = Cards.Profiles.create(Cards.PROFILE[key])
		verify(key,"complete archived camera transform + FOV", room.camera.transform.is_equal_approx(reference.get_node("Camera3D").transform)
			and is_equal_approx(room.camera.fov,34.5))
		reference.free()
	if AREAS.has(key):
		var world_cells := {}
		var zones := 0
		for id: String in space.regions:
			var zone = space.regions[id]
			var rendered := []
			for cell: Vector2i in zone.rendered_cells():
				var at := Vector2i(roundi(zone.position.x), roundi(zone.position.z)) + cell
				rendered.append([at.x,at.y])
				world_cells[at] = true
				var half_size := Vector2(record.floor_size[0],record.floor_size[1]) / 2.0
				verify(key,"%s %s full tile in bounds"%[id,cell],absf(at.x)+0.5 <= half_size.x and absf(at.y)+0.5 <= half_size.y)
			if not rendered.is_empty():
				zones += 1
			record.zones[id] = {"center":xyz(zone.position),"cells":rendered,"kind":zone.kind}
		verify(key,"distinct zones / integer grid centres", [zones,world_cells.size()] == AREAS[key])
		total_areas += zones
		total_cells += world_cells.size()
	if key in ["R1","R4"]:
		verify(key,"arrival retains eight passive corner bars",space.get_node("ReceivingFloor").find_children("*","MeshInstance3D",true,false).size()==8)
	if key == "R2":
		var pyramid: MeshInstance3D = space.actors["N04-S"].find_child("PyramidFront",true,false)
		var black: MeshInstance3D = space.actors["N04-S"].find_child("BlockBody",true,false)
		verify(key,"separate porcelain pyramid & black body",pyramid.material_override.resource_name == "ShieldPorcelain" and black.material_override == null)
	samples[key] = record

func safety(key: String, room: Node3D, space: Space) -> void:
	if key in ["H","CP03"]:
		var part: MeshInstance3D = room.get_node("Floor/Main")
		var deck := part.global_transform * part.get_aabb()
		verify(key,"three clear floor columns",(Vector2(deck.position.x,deck.end.x)).is_equal_approx(Vector2(-1.5,1.5)))
		verify(key,"includes both thresholds",is_equal_approx(deck.end.z,-8.5) and is_equal_approx(deck.size.z,5 if key=="H" else 4))
		var nearest := -INF
		for at in space.cue_times:
			space.sample_base(at+0.16)
			nearest = maxf(nearest,bounds(space.actors["H-01" if key=="H" else "CP-03"]).end.x)
		verify(key,"functional geometry outside passage at every cue",nearest <= -1.5)
		samples[key].corridor = {"floor":[xyz(deck.position),xyz(deck.end)], "nearest_prop_x":nearest}
		if key == "H":
			var bay: MeshInstance3D = room.get_node("Floor/Bay")
			verify(key,"adjoining 3x3 repair bay", bay.mesh.size == Vector2(3,3) and bay.position == Vector3(-3,0,-11))
		else:
			verify(key,"CP-03 wall mount & inlay",space.actors["CP-03"].position == Vector3(-2.20,1,-10)
				and room.get_node("Floor/SnapshotTrace1").position.is_equal_approx(Vector3(0,.005,-10.0)))
	if key == "REST":
		for pair in [["F",-2,0],["Capacity",3,0],["CP-02",0,-2],["P-02",0,-4]]:
			verify(key,pair[0]+" placement",space.actors[pair[0]].position==Vector3(pair[1],0,pair[2]))
		space.sample_base(4.66)
		verify(key,"P-02 one-way release after deliberate skip",space.actors["P-02"].state=="ready" and space.actors["CP-02"].state=="skipped")
	if key == "CORE":
		verify(key,"arrival-only inlay and required CP",space.cleaner.position==Vector3(0,0,3) and
			space.actors["CP-BOSS"].position==Vector3.ZERO and not space.actors.has("P-03"))
		space.sample_base(1.76)
		verify(key,"negative-Z gate opens after CP",not room.get_node("Gates").get_child(0).is_visible_in_tree())
	if key == "STORY":
		space.sample_base(1.27)
		verify(key,"P-01 locked with story only",space.actors["P-01"].state=="locked")
		space.sample_base(2.2)
		verify(key,"P-01 opens after required CP",space.actors["P-01"].state=="ready")

func run() -> void:
	for key: String in Cards.KEYS:
		var room = Cards.make_room(key)
		root.add_child(room)
		var space := Space.new()
		room.add_child(space)
		space.configure(key)
		all_rooms(key, room, space)
		safety(key, room, space)
		room.free()
	verify("all","five rooms with 13 zones / 225 distinct cells", total_areas==13 and total_cells==225)
	var links := {}
	for pair in LINKS:
		var a: String = pair[0]
		var b: String = pair[1]
		var start: float = DOMAIN_Z[a] - samples[a].floor_size[1]/2.0
		var finish: float = DOMAIN_Z[b] + samples[b].floor_size[1]/2.0
		links[a+"→"+b] = [start,finish,start-finish]
		verify("connections",a+" → "+b+" length including thresholds", is_equal_approx(start-finish, pair[2]))
	var report := {"checks":checks,"failures":failures,"rooms":samples,"connections_sector_z":links,
		"infected_zones":total_areas,"unique_infected_cells":total_cells, "coordinate_policy":
		"Per-room initial local centres. STORY fittings, R6 exit mounting and passive arrival-paint extent are inspection placements; regional transfer does not join sectors on one Z axis."}
	var args := OS.get_cmdline_user_args()
	if args.size()==1:
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_line(JSON.stringify(report,"  "))
		file.close()
	print("E5_LAYOUT ", checks.size(), " failures ", failures)
	quit(int(not failures.is_empty()))
