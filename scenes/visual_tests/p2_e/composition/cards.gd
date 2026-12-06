extends RefCounted

const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
const Functions := preload("res://scenes/visual_tests/p2_e/functions/layout.gd")
const KEYS := ["T1", "T2", "R1", "R2", "R3", "R4", "R5", "R6", "B", "H", "CP03", "REST", "CORE", "STORY"]
const PROFILE := {"T1":0, "T2":0, "R1":1, "R2":1, "R3":2, "R4":1, "R5":1, "R6":2, "B":3}
const START := {"T1":Vector2(0,4), "T2":Vector2(0,4), "R1":Vector2(-1,6), "R2":Vector2(-1,6),
	"R3":Vector2(0,8), "R4":Vector2(-1,6), "R5":Vector2(-2,6), "R6":Vector2(0,8), "B":Vector2(0,10)}
const INITIAL := {
	"T1":{"N01":Vector2(0,-3)}, "T2":{"N03":Vector2(-2,-2), "N01":Vector2(4,-3)},
	"R1":{"N02":Vector2(0,-1)}, "R2":{"N04":Vector2(-4,-4), "N04-S":Vector2(6,-6)},
	"R3":{"N03-R":Vector2(-2,-1), "N03":Vector2(7,0)},
	"R4":{"S-V01":Vector2(-5,-2), "S-V02":Vector2(5,-4), "N01":Vector2(6,0)},
	"R5":{"N01":Vector2(0,-6)}, "R6":{"S-V02":Vector2(-6,-5), "S-V01":Vector2(6,-5), "N03-R":Vector2(1,-1)},
	"B":{"Boss":Vector2(0,-2)}}
const SPAWNS := {"R4":{"G1":Vector2(-7,0), "G2":Vector2(-3,0)},
	"R6":{"G1":Vector2(8,0), "G2":Vector2(4,1)}, "B":{"G1":Vector2(8,-5), "G2":Vector2(9,3)}}
const BOSS_SOURCES := [Vector2(-8,-4), Vector2(-8,4), Vector2(0,-8)]
const R5_DEPLOY := [[0.0,"N01",Vector2(0,-6)], [10.0,"N01",Vector2(-7,-2)],
	[10.0,"N04",Vector2(7,-1)], [22.0,"N02",Vector2(7,-5)], [22.0,"N04",Vector2(-7,-5)]]
# Only these ends have no adjacent walkable room. Transfers use floor receivers.
const CLOSED_END := {"T1":1, "R1":1, "R4":1, "R6":-1, "B":-1, "REST":-1, "STORY":-1, "CORE":1}
const SAFE := {"H":"repair", "CP03":"checkpoint", "REST":"rest", "CORE":"core"}
# No exact tile was specified for these instruments. These are display positions
# within the specified sector / room, not proposals for a new frozen coordinate.
const STORY_SAMPLE := {"CP-01":Vector2(-1,0), "P-01":Vector2(1,-2.6)}
const R6_EXIT_SAMPLE := Vector2(0,-8.7)

static func make_room(key: String) -> Node3D:
	if PROFILE.has(key):
		return Profiles.create(PROFILE[key])
	if SAFE.has(key):
		return Functions.make_room(SAFE[key])
	assert(key == "STORY")
	var story = Profiles.ROOM.instantiate()
	story.clear_columns = 11
	story.clear_rows = 9
	story.get_node("Camera3D").position *= 13.0 / 21.0
	return story

static func connect_ends(room: Node3D, key: String) -> void:
	if not CLOSED_END.has(key):
		return
	var side: int = CLOSED_END[key]
	var walls := room.get_node("Walls")
	var opaque: Material = walls.get_child(0).material_override
	for cell: MeshInstance3D in room.get_node("Gates").get_children():
		if signf(cell.position.z) == side:
			cell.reparent(walls, false)
			cell.material_override = opaque
	for label in ["EntryThreshold" if side == 1 else "ExitThreshold", "ApproachPlinth%d" % side]:
		room.get_node("Surround/" + label).hide()
