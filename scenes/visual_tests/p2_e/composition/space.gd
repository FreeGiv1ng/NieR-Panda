extends Node3D

const Cards := preload("res://scenes/visual_tests/p2_e/composition/cards.gd")
const Events := preload("res://scenes/visual_tests/p2_e/functions/events.gd")
const Entity := preload("res://assets/functions/entity.gd")
const Ground := preload("res://scenes/visual_tests/p2_e/infection/presets.gd")
const Region := preload("res://assets/infection/region.gd")
const Teaching := preload("res://scenes/visual_tests/p2_e/composition/teaching.gd")
const Block := preload("res://assets/models/p2_c/block_black.tscn")
const Cylinder := preload("res://assets/models/p2_c/cylinder.tscn")
const Orb := preload("res://assets/models/p2_c/sphere.tscn")
const MODELS := {"CLEANER":preload("res://assets/models/p2_c/cleaner.tscn"),
	"N01":Block, "N04":Block, "N04-S":preload("res://assets/models/p2_c/block_shield.tscn"),
	"N02":Cylinder, "N03":Cylinder, "N03-R":Cylinder, "S-V01":Orb, "S-V02":Orb,
	"Boss":preload("res://assets/boss/panda_core.tscn")}

var key: String
var room: Node3D
var cleaner: Node3D
var actors := {}
var ground: Ground
var regions := {}
var particles_enabled := true
var cue_times: Array = [0.0]
var cue_labels: Array = ["正式部署"]
var duration := 0.0
# Adapter fields consumed directly by the archived E.4 preview timeline.
var exhibit: String
var entities := {}
var events: Events
var teaching: Teaching

func configure(room_id: String) -> void:
	key = room_id
	room = get_parent()
	Cards.connect_ends(room, key)
	exhibit = Cards.SAFE.get(key, "r1" if key == "R1" else "")
	var start: Vector2 = Cards.START.get(key, Cards.Functions.PLAYER_START.get(exhibit, Vector2(0,2.6)))
	cleaner = add_actor("CLEANER", "CLEANER", start)
	var enemies: Dictionary = Cards.INITIAL.get(key, {})
	for id: String in enemies:
		add_actor(id, id, enemies[id])
	if key == "R5":
		add_actor("Guardian", "Guardian", Cards.Functions.GUARDIAN)
	for id: String in enemies:
		if id in ["N01", "N04", "N04-S"]:
			actors[id].look_at(actors.Guardian.position if key == "R5" else cleaner.position)
	if not exhibit.is_empty():
		for serial: String in Cards.Functions.centers(exhibit):
			var at: Vector2 = Cards.Functions.centers(exhibit)[serial]
			var id := serial.get_slice(".",1) if key == "R1" else serial
			var entity := add_actor(id, Cards.Functions.CATALOG[serial][0], at)
			entities[serial] = entity
			if key == "CP03":
				entity.position = Cards.Functions.Hall.CP03_MOUNT
		events = Events.new()
		add_child(events)
		events.configure(self)
		cue_times = events.cue_times
		cue_labels = events.cue_labels
		duration = events.duration
		if key == "R1":
			ground = events.network
		regions = events.zones
	elif Ground.LAYOUT.has(key):
		ground = Ground.new()
		ground.reset(key)
		for zone in ground.layout:
			var region := Region.new()
			region.name = "Ground" + String(zone.id)
			add_child(region)
			region.position = Vector3(zone.center.x, 0, zone.center.y)
			region.configure(zone.kind, Ground.cells(zone.template), zone.source)
			regions[zone.id] = region
	if key == "R6":
		add_actor("P-03", "portal", Cards.R6_EXIT_SAMPLE)
	if key in ["R1", "R4"]:
		# The area transition ends at the next room start. Show the same passive
		# receiving inlay as CORE ACCESS, with no operable portal on this side.
		var arrival := Events.new()
		arrival.name = "ReceivingFloor"
		add_child(arrival)
		arrival._landing_marker(cleaner.position)
	if key == "STORY":
		for id: String in Cards.STORY_SAMPLE:
			add_actor(id, Cards.Functions.CATALOG[id][0], Cards.STORY_SAMPLE[id])
		cue_times = [0.0, 1.0, 2.0]
		cue_labels = ["剧情前 · 平台锁定", "必要剧情后 · 检查点待确认", "模拟成功建档 · 单向开放"]
		duration = 2.8
		for gate: Node3D in room.get_node("Gates").get_children():
			gate.hide()
	if key in ["T1", "T2", "R1", "R2"]:
		teaching = Teaching.new()
		add_child(teaching)
		teaching.configure(self)
		if key != "R1":
			cue_times = teaching.cue_times
			cue_labels = teaching.cue_labels
			duration = teaching.duration
	sample_base(0.0)

func add_actor(id: String, kind: String, at: Vector2) -> Node3D:
	var actor: Node3D
	if MODELS.has(kind):
		actor = MODELS[kind].instantiate()
	else:
		var entity := Entity.new()
		entity.configure("guardian" if kind == "Guardian" else kind, id == "CP-03")
		actor = entity
	actor.name = id
	actor.position = Vector3(at.x, 0.0, at.y)
	add_child(actor)
	actors[id] = actor
	return actor

func draw_ground(t: float) -> void:
	for id: String in regions:
		var region: Region = regions[id]
		if ground != null:
			region.set_state(ground.data[id].remaining, ground.data[id].infected)
		region.sample(t, particles_enabled)

func sample_base(t: float) -> void:
	if events != null:
		events.sample_at(t)
	if teaching != null:
		teaching.sample_at(t)
	if key == "STORY":
		var success := t >= 2.0
		actors["CP-01"].set_state("active" if success else "ready")
		actors["P-01"].set_state("ready" if Cards.Functions.portal_available("P-01",
			{"story":t >= 1.0, "CP-01":actors["CP-01"].state}) else "locked")
		for id in ["CP-01", "P-01"]:
			actors[id].sample(t)
	draw_ground(t)
