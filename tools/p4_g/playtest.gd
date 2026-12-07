extends SceneTree

const CHECKPOINTS := "res://docs/evidence/p4-g/checkpoint/win30"
const RECORD := "commit-0000000000000004"
const Store := preload("res://scripts/recovery/checkpoint_store.gd")


func _initialize() -> void:
	open_review.call_deferred()


func open_review() -> void:
	var capacity := 6 if OS.get_cmdline_user_args().has("--six") else 5
	var game := create_campaign(capacity)
	if game == null:
		quit(1)
		return
	root.add_child(game)
	current_scene = game


static func create_campaign(capacity: int) -> Node:
	var route := "lock-six" if capacity == 6 else "old-five"
	var sample := CHECKPOINTS.path_join(route).path_join("write").path_join(RECORD + ".bin.gz")
	return create_from_record(sample,"CP-BOSS",capacity)


static func create_from_record(sample: String, checkpoint: String, capacity: int) -> Node:
	var generation := sample.get_file().trim_suffix(".bin.gz")
	var bytes := FileAccess.get_file_as_bytes(sample).decompress_dynamic(Store.LIMIT,FileAccess.COMPRESSION_GZIP)
	# Each launch owns a new slot, separate even from earlier playtest runs.
	var slot := "user://p4-g-playtest".path_join(Crypto.new().generate_random_bytes(16).hex_encode())
	var target := ProjectSettings.globalize_path(slot.path_join(generation))
	if bytes.is_empty() or DirAccess.make_dir_recursive_absolute(target) != OK:
		push_error("无法准备独立 CP-BOSS 试玩档")
		return null
	var file := FileAccess.open(target.path_join(Store.RECORD),FileAccess.WRITE)
	if file == null or not file.store_buffer(bytes):
		push_error("无法复制战前存档")
		return null
	file.close()
	var disk := Store.new(slot).read_slot()
	if not disk.ok or disk.state != "checkpoint" or disk.snapshot.checkpoint != checkpoint or disk.snapshot.max_hp != capacity:
		push_error("战前存档未通过正式读取校验")
		return null
	var game = load("res://scenes/game/campaign.tscn").instantiate()
	game.slot_directory = slot
	print("P4 PLAYTEST ",checkpoint," ",capacity," HP ",disk.fingerprint)
	return game
