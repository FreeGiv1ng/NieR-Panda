extends RefCounted

const BUSES := [&"Master", &"Music", &"SFX"]
const SIZES := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
const DEFAULT_SIZE := Vector2i(1280, 720)

var levels := PackedInt32Array([100, 80, 90])
var fullscreen := false
var resolution := DEFAULT_SIZE
var load_error := OK
var _path: String
var _window: Window


func _init(window: Window, path := "user://purge_settings.cfg") -> void:
	_window = window
	_path = ProjectSettings.globalize_path(path)
	for bus in BUSES.slice(1):
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	var config := ConfigFile.new()
	load_error = config.load(_path)
	if load_error == OK:
		for i in BUSES.size():
			var value: Variant = config.get_value("audio", BUSES[i], levels[i])
			if value is int:
				levels[i] = clampi(value, 0, 100)
		fullscreen = config.get_value("display", "fullscreen", false) == true
		var saved_size: Variant = config.get_value("display", "resolution", DEFAULT_SIZE)
		if saved_size in SIZES:
			resolution = saved_size
	elif load_error == ERR_FILE_NOT_FOUND:
		load_error = OK
	for i in BUSES.size():
		_apply_volume(i)
	apply_display()


func volume(index: int, value: int) -> void:
	levels[index] = clampi(value, 0, 100)
	_apply_volume(index)


func _apply_volume(index: int) -> void:
	var bus := AudioServer.get_bus_index(BUSES[index])
	AudioServer.set_bus_mute(bus, levels[index] == 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, levels[index] / 100.0)))


func window_sizes() -> Array[Vector2i]:
	var available: Array[Vector2i] = []
	var usable := _usable_rect().size
	for candidate: Vector2i in SIZES:
		if DisplayServer.get_name() == "headless" or candidate.x <= usable.x and candidate.y <= usable.y:
			available.append(candidate)
	if available.is_empty():
		available.append(SIZES[0])
	return available


func apply_display() -> void:
	var choices := window_sizes()
	if resolution not in choices:
		resolution = choices.back()
	if DisplayServer.get_name() == "headless":
		return
	var desired := Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	if _window.mode != desired:
		_window.mode = desired
	if not fullscreen:
		_window.size = resolution
		var usable := _usable_rect()
		_window.position = usable.position + (usable.size - _window.size) / 2


func _usable_rect() -> Rect2i:
	return DisplayServer.screen_get_usable_rect(_window.current_screen)


func defaults() -> Error:
	fullscreen = false
	resolution = DEFAULT_SIZE
	for i in BUSES.size():
		volume(i, [100, 80, 90][i])
	apply_display()
	return save()


func save() -> Error:
	var config := ConfigFile.new()
	for i in BUSES.size():
		config.set_value("audio", BUSES[i], levels[i])
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "resolution", resolution)
	var error := DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	if error != OK:
		return error
	var temp := _path + "." + Crypto.new().generate_random_bytes(8).hex_encode()
	error = config.save(temp)
	if error == OK:
		error = DirAccess.rename_absolute(temp, _path)
	if error != OK and FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	return error
