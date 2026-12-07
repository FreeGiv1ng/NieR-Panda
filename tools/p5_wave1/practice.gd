extends SceneTree

const Campaign := preload("res://scenes/game/campaign.tscn")
const Store := preload("res://scripts/recovery/checkpoint_store.gd")
const FIXTURES := {
	"data": ["res://tools/p5_wave1/checkpoints/cp01.bin.gz", 1, "checkpoint", "CP-01"],
	"process": ["res://tools/p5_wave1/checkpoints/cp02.bin.gz", 2, "checkpoint", "CP-02"],
	"core": ["res://docs/evidence/p4-h/routes/all-30/cp-0000000000000004.bin.gz", 4, "checkpoint", "CP-BOSS"],
	"report": ["res://docs/evidence/p4-h/routes/all-30/completed-0000000000000005.bin.gz", 5, "completed", "CP-BOSS"],
}


func _initialize() -> void:
	open_practice.call_deferred()


func open_practice() -> void:
	var args := OS.get_cmdline_user_args()
	var stage: String = args[0] if not args.is_empty() else "empty"
	var base: String = args[1] if args.size() > 1 else "user://p5-wave1/playtest"
	if mount(root, base, stage) == null:
		quit(1)


static func mount(parent: Window, base: String, stage: String) -> Node:
	var profile := base.path_join(Crypto.new().generate_random_bytes(12).hex_encode())
	var slot := profile.path_join("checkpoint")
	if stage != "empty" and not copy_record(slot, stage):
		push_error("PURGE: independent practice record could not be prepared for " + stage)
		return null
	var game := Campaign.instantiate()
	game.slot_directory = slot
	game.settings_profile = profile.path_join("settings.cfg")
	game.show_formal_software = true
	parent.add_child(game)
	return game


static func copy_record(slot: String, stage: String) -> bool:
	if not FIXTURES.has(stage):
		return false
	var fixture: Array = FIXTURES[stage]
	var bytes := FileAccess.get_file_as_bytes(fixture[0]).decompress_dynamic(Store.LIMIT, FileAccess.COMPRESSION_GZIP)
	var target := ProjectSettings.globalize_path(slot.path_join(Store._name(fixture[1])))
	if bytes.is_empty() or DirAccess.make_dir_recursive_absolute(target) != OK:
		return false
	var out := FileAccess.open(target.path_join(Store.RECORD), FileAccess.WRITE)
	if out == null or not out.store_buffer(bytes):
		return false
	out.close()
	var disk := Store.new(slot).read_slot()
	return disk.state == fixture[2] and disk.snapshot.get("checkpoint") == fixture[3]
