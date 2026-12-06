extends RefCounted

const Schema := preload("res://scripts/recovery/checkpoint_schema.gd")
const PREFIX := "commit-"
const RECORD := "checkpoint.bin"
const MAGIC := "NP3F0001"
const LIMIT := 2 * 1024 * 1024
const HEADER_SIZE := 40 # eight ASCII bytes, then SHA-256 of the payload

var directory: String


func _init(root := "user://checkpoint") -> void:
	directory = ProjectSettings.globalize_path(root)


static func _result(state: String, snapshot := {}, fingerprint := "", error := "", generation := 0) -> Dictionary:
	return {"ok":error.is_empty(), "state":state, "snapshot":snapshot,
		"fingerprint":fingerprint, "error":error, "generation":generation}


static func _failed(previous: Dictionary, error: String) -> Dictionary:
	var reply := previous.duplicate()
	reply.ok = false
	reply.error = error
	return reply


static func _name(generation: int) -> String:
	return PREFIX + "%016d" % generation


static func _hash(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()


static func _encode(generation: int, snapshot: Dictionary) -> PackedByteArray:
	var payload := var_to_bytes([generation, snapshot])
	var bytes := MAGIC.to_ascii_buffer()
	bytes.append_array(_hash(payload))
	bytes.append_array(payload)
	return bytes


static func _read_record(path: String, expected_generation: int) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _result("invalid", {}, "", "record_open")
	var size := file.get_length()
	if size <= HEADER_SIZE or size > LIMIT:
		return _result("invalid", {}, "", "record_length")
	var bytes := file.get_buffer(size)
	file.close()
	if bytes.size() != size or bytes.slice(0, 8) != MAGIC.to_ascii_buffer():
		return _result("invalid", {}, "", "record_format")
	var payload := bytes.slice(HEADER_SIZE)
	if _hash(payload) != bytes.slice(8, HEADER_SIZE):
		return _result("invalid", {}, "", "record_digest")
	var body = bytes_to_var(payload) # Object deserialization stays disabled.
	if not body is Array or body.size() != 2 or not body[0] is int or body[0] != expected_generation or not body[1] is Dictionary:
		return _result("invalid", {}, "", "record_generation")
	var snapshot: Dictionary = body[1]
	if not snapshot.is_empty() and not Schema.validate(snapshot):
		return _result("invalid", {}, "", "record_schema")
	var kind: String = "empty" if snapshot.is_empty() else snapshot.kind
	return _result(kind, snapshot, _hash(bytes).hex_encode(), "", expected_generation)


func read_slot() -> Dictionary:
	if FileAccess.file_exists(directory):
		return _result("invalid", {}, "", "root_is_file")
	if not DirAccess.dir_exists_absolute(directory):
		return _result("empty")
	var dir := DirAccess.open(directory)
	if dir == null or dir.list_dir_begin() != OK:
		return _result("invalid", {}, "", "root_open")
	var latest := 0
	var name := dir.get_next()
	while not name.is_empty():
		if name.begins_with(PREFIX):
			var suffix := name.trim_prefix(PREFIX)
			var n := suffix.to_int()
			if not dir.current_is_dir() or n <= 0 or _name(n) != name:
				return _result("invalid", {}, "", "commit_identity")
			latest = maxi(latest, n)
		name = dir.get_next()
	dir.list_dir_end()
	if latest == 0:
		return _result("empty")
	return _read_record(directory.path_join(_name(latest)).path_join(RECORD), latest)


func write_slot(snapshot: Dictionary, expected_fingerprint: String) -> Dictionary:
	if snapshot.is_empty() or not Schema.validate(snapshot):
		return _failed(read_slot(), "candidate_schema")
	return _commit(snapshot, expected_fingerprint)


func clear_slot(expected_fingerprint: String) -> Dictionary:
	return _commit({}, expected_fingerprint)


func _commit(snapshot: Dictionary, expected_fingerprint: String) -> Dictionary:
	var old := read_slot()
	if not old.ok or old.fingerprint != expected_fingerprint:
		return _failed(old, old.error if not old.ok else "slot_changed")
	if snapshot.is_empty() and old.state == "empty":
		return old
	var generation := int(old.generation) + 1
	var bytes := _encode(generation, snapshot)
	if bytes.size() > LIMIT:
		return _failed(old, "candidate_size")
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return _failed(old, "create_root")
	var candidate := directory.path_join("pending-" + Crypto.new().generate_random_bytes(16).hex_encode())
	if DirAccess.make_dir_absolute(candidate) != OK:
		return _failed(old, "create_candidate")
	var result := _publish(candidate, old, bytes, generation)
	if not result.ok:
		# Only our own candidate. Other processes may be preparing theirs.
		DirAccess.remove_absolute(candidate.path_join(RECORD))
		DirAccess.remove_absolute(candidate)
	return result


func _publish(candidate: String, old: Dictionary, bytes: PackedByteArray, generation: int) -> Dictionary:
	var path := candidate.path_join(RECORD)
	_at_boundary("create", path)
	var file := _open_for_write(path)
	if file == null:
		return _failed(old, "open_candidate")
	var written := file.store_buffer(bytes)
	file.flush()
	var complete := written and file.get_position() == bytes.size() and file.get_error() == OK
	file.close()
	if not complete:
		return _failed(old, "write_candidate")
	_at_boundary("closed", path)
	var prepared := _read_record(path, generation)
	if not prepared.ok or prepared.fingerprint != _hash(bytes).hex_encode():
		return _failed(old, "verify_candidate")
	_at_boundary("prepared", path)
	var before_move := read_slot()
	if not before_move.ok or before_move.fingerprint != old.fingerprint:
		return _failed(before_move, before_move.error if not before_move.ok else "slot_changed")
	var target := directory.path_join(_name(generation))
	# Publish a whole directory. Windows MoveFileW rejects an existing directory.
	# Never rename a file over a live checkpoint on this engine version.
	if DirAccess.rename_absolute(candidate, target) != OK:
		return _failed(old, "publish_candidate")
	_at_boundary("committed", target.path_join(RECORD))
	var current := read_slot()
	if not current.ok or current.fingerprint != prepared.fingerprint:
		# A delayed writer may re-create an already retired ordinal. A later
		# committed generation always wins. Never acknowledge a stale proposal.
		if int(current.generation) > generation + 1:
			_remove_retired(target)
		return _failed(current, "slot_changed")
	var dir := DirAccess.open(directory)
	if dir != null:
		for entry in dir.get_directories():
			if entry.begins_with(PREFIX) and entry.trim_prefix(PREFIX).to_int() < generation - 1:
				_remove_retired(directory.path_join(entry))
	return prepared


static func _remove_retired(folder: String) -> void:
	DirAccess.remove_absolute(folder.path_join(RECORD))
	DirAccess.remove_absolute(folder)


func _open_for_write(path: String) -> FileAccess:
	return FileAccess.open(path, FileAccess.WRITE)


# Isolated storage fixtures stop the real writer at these synchronous boundaries.
func _at_boundary(_phase: String, _path: String) -> void:
	pass
