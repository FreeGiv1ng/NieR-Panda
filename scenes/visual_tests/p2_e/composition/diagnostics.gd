extends Node3D

const Sphere := preload("res://assets/models/p2_c/sphere.tscn")
const N := preload("res://assets/projectiles/p2_c/n.tscn")
const White := preload("res://assets/projectiles/p2_c/player.tscn")
const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
# These offsets are diagnostic world placements, independent of navigation.
const FUNCTION_KEYS := {"R1":"A", "R5":"Guardian", "H":"H-01", "CP03":"CP-03",
	"REST":"F", "CORE":"CP-BOSS", "STORY":"CP-01"}
const FUNCTION_STANDS := {"R1": Vector2(-4,2.25), "R5": Vector2(1.5,4),
	"H": Vector2(-1.95,-11), "CP03": Vector2(0,-10), "REST": Vector2(-2,1.25),
	"CORE": Vector2(0,1.5), "STORY": Vector2(0,1.5)}
var key: String
var space
var probe_index := 0
var target_node: Node3D
var description := ""
var target_id := ""
var samples := {}
var player: Node3D
var player_position: Vector3
var moved_player := false

func configure(room_key: String, room_space) -> void:
	key = room_key
	space = room_space
	player = space.actors["CLEANER"]
	if key == "R3":
		_add_sample("DarkSphere", Sphere)
		_add_sample("InertiaN", N)
	elif key in ["T1","T2","R2","R4","R6"]:
		_add_sample("WallWhite", White)
	set_probe(0)

func _add_sample(id: String, scene: PackedScene) -> void:
	var node: Node3D = scene.instantiate()
	node.name = id
	add_child(node)
	node.hide()
	samples[id] = node

func set_probe(index: int) -> void:
	if moved_player:
		player.position = player_position
	moved_player = false
	probe_index = posmod(index, 3)
	for node in samples.values():
		node.hide()
	player_position = player.position
	resample()

func _use(id: String, note: String, node: Node3D) -> void:
	target_id = id
	description = note
	target_node = node

func _move_player(point: Vector2, note: String) -> void:
	player.position = Vector3(point.x, 0.0, point.y)
	moved_player = true
	_use("CLEANER", note, player)

func _show_sample(id: String, pos: Vector3, note: String) -> void:
	var node: Node3D = samples[id]
	node.position = pos
	node.show()
	_use(id, note, node)

func resample() -> void:
	var id: String = FUNCTION_KEYS.get(key, "")
	if probe_index == 0:
		if space.actors.has(id):
			_use(id, "房卡功能位置 / 查看器安装位", space.actors[id])
		else:
			_use("CLEANER", "房卡时间切片中的玩家", player)
		return
	if key == "B":
		if probe_index == 1:
			_move_player(Vector2(0,-3.99), "Boss 正后：1.50 格诊断圆与玩家网格相切，中心距 1.99 格")
		else:
			_move_player(Vector2(0,-3.05), "故意进入 Boss 参考圆，中心距 1.05 格")
		return
	if key == "R3":
		if probe_index == 1:
			_move_player(Vector2(-5.60,-5), "CLEANER 位于普通感染 A 内的移动参考")
		else:
			_show_sample("InertiaN", Vector3(6,0.58,2), "N 弹对照于惯性 D；另在普通感染 A 加入非房卡黑球")
			var orb: Node3D = samples.DarkSphere
			orb.position = Vector3(-6,0,-5)
			orb.show()
		return
	if space.actors.has(id):
		if probe_index == 1:
			_move_player(FUNCTION_STANDS[key], "功能实体附近的接近参考")
		else:
			var position3: Vector3 = space.actors[id].position
			_move_player(Vector2(position3.x, position3.z), "玩家平面中心故意与实体模型中心重叠")
		return
	# Continuous-position reference against the near opaque wall, clear of the doorway.
	var profile := 0 if key in ["T1","T2"] else (2 if key == "R6" else 1)
	var near_edge: float = Profiles.SIZES[profile].y * 0.5
	if probe_index == 1:
		_move_player(Vector2(3.8, near_edge - 0.75), "靠近完整白墙，网格整体留在可见地板内")
	elif samples.has("WallWhite"):
		_show_sample("WallWhite", Vector3(3.8,0.58,near_edge - 0.12), "白弹近侧墙交界人工样位，弹丸包络跨边")
	else:
		_use("CLEANER", "本空间使用玩家当前位置作为参照", player)

func get_record() -> Dictionary:
	var p := target_node.global_position
	var result := {"index": probe_index, "target": target_id, "description": description,
		"placement": ["room_card", "movement_reference", "artificial"][probe_index],
		"xyz": [p.x,p.y,p.z]}
	if key == "R3" and probe_index == 2:
		result["extra"] = {"DarkSphere": [-6,0,-5]}
	return result
