extends SceneTree

const Store := preload("res://scripts/recovery/checkpoint_store.gd")
const World := preload("res://scripts/world/infection_world.gd")


class ProbeStore extends Store:
	var action := ""
	var sync_path := ""

	func _open_for_write(path: String) -> FileAccess:
		if action == "write_failure":
			FileAccess.open(path, FileAccess.WRITE).close()
			return FileAccess.open(path, FileAccess.READ)
		return super(path)

	func _at_boundary(phase: String, path: String) -> void:
		if action == "create_failure" and phase == "create":
			DirAccess.make_dir_absolute(path)
		if action == "verify_failure" and phase == "closed":
			var truncated := FileAccess.open(path, FileAccess.WRITE)
			truncated.store_8(1)
			truncated.close()
		if action == "publish_failure" and phase == "prepared":
			# Remove our candidate's name so the actual MoveFileW fails.
			DirAccess.rename_absolute(path.get_base_dir(), path.get_base_dir() + "-moved")
		if action == "wait_" + phase:
			var marker := FileAccess.open(sync_path, FileAccess.WRITE)
			marker.store_string(phase)
			marker.close()
			while not FileAccess.file_exists(sync_path + ".resume"):
				OS.delay_msec(10)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 5 or args[0] != "--isolated-slot":
		quit(2)
		return
	var store := ProbeStore.new(args[1])
	store.action = args[2]
	store.sync_path = args[4]
	var old := store.read_slot()
	var seed_value := args[3].to_int()
	var snapshot := _fixture(seed_value)
	var result: Dictionary
	match store.action:
		"read":
			result = old
		"clear":
			result = store.clear_slot(old.fingerprint)
		"stale":
			result = store.write_slot(snapshot, "")
		"format","digest","truncated","version","hp","identity","config","bad_cell","wrong_generation","impossible_terminal":
			var generation: int = old.generation
			var path := store.directory.path_join(Store._name(generation)).path_join(Store.RECORD)
			var bytes := FileAccess.get_file_as_bytes(path)
			match store.action:
				"format": bytes[0] ^= 1
				"digest": bytes[10] ^= 1
				"truncated": bytes = bytes.slice(0, 20)
				"version": snapshot.version = 99
				"config": snapshot.config = "other"
				"hp": snapshot.hp = 7
				"identity": snapshot.world.zones["unknown"] = {"infected":true, "remaining":[]}
				"bad_cell": snapshot.world.zones["R2.A"].remaining[0] = Vector2i(99, 99)
				"wrong_generation": generation += 1
				"impossible_terminal": snapshot.world.terminals["R1"] = "success"
			if store.action not in ["format","digest","truncated"]:
				bytes = Store._encode(generation, snapshot)
			var out := FileAccess.open(path, FileAccess.WRITE)
			out.store_buffer(bytes)
			out.close()
			result = store.read_slot()
		_:
			result = store.write_slot(snapshot, old.fingerprint)
	var data: Dictionary = result.snapshot
	print("STORE_RESULT " + JSON.stringify({"ok":result.ok,"state":result.state,
		"error":result.error, "seed":data.get("seed",-1), "fingerprint":result.fingerprint,
		"generation":result.generation, "round_trip":data == _fixture(data.get("seed", 0)) if not data.is_empty() else false,
		"prior":old.fingerprint, "prior_state":old.state}))
	quit()


func _fixture(seed_value: int) -> Dictionary:
	var world := World.new()
	# Leave a partial typed cell array in the committed checkpoint.
	world.pulse("R2", Vector3(-7,0,0), 1.75)
	var state := world.snapshot()
	state.story_complete = true
	state.checkpoints["CP-01"] = "active"
	return {"version":1,"config":"p3-f.1","kind":"checkpoint","checkpoint":"CP-01",
		"room":"STORY","spawn":Vector3(0,0,1.5),"hp":5,"max_hp":5,"energy":100.0,
		"seed":seed_value,"world":state,"missions":{},"completed":false}
