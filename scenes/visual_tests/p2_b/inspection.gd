extends Control

const CANVAS_SIZE := Vector2(1920, 1080)
const FLOOR := Plane(Vector3.UP, 0.0)

@onready var stage: SubViewport = $Stage
@onready var room = $Stage/Room
@onready var hud = $Stage/Hud
@onready var picture: TextureRect = $Picture

var content_rect := Rect2()
var accepted_clicks := 0
var gates_open := false
var diagnostics := false
var focused := false
var last_valid_xz: Variant = null
var input_log := false
var capture_dir := ""
var capture_number := 0


func _ready() -> void:
	var window := get_window()
	window.title = "NieR:Panda | P2-B"
	# The enclosing window keeps its OS/launcher size. Only its contents are fitted.
	picture.texture = stage.get_texture()
	for arg in OS.get_cmdline_user_args():
		if arg == "--p2b-input-log":
			input_log = true
		elif arg.begins_with("--p2b-capture-dir="):
			capture_dir = arg.trim_prefix("--p2b-capture-dir=")
	focused = window.has_focus()
	_fit_picture()
	resized.connect(_on_resize)
	window.focus_entered.connect(_set_focus.bind(true))
	window.focus_exited.connect(_set_focus.bind(false))
	window.mouse_exited.connect(_show_cursor)
	_sample_current("ready")


func _fit_picture() -> void:
	# Keep the limiting dimension exact, even at odd client sizes. Integer origins
	# also keep the first visible pixel and the first accepted mouse coordinate aligned.
	var fitted_size := Vector2(size.x, size.x * 9.0 / 16.0)
	if fitted_size.y > size.y:
		fitted_size = Vector2(size.y * 16.0 / 9.0, size.y)
	content_rect = Rect2(((size - fitted_size) * 0.5).round(), fitted_size)
	picture.position = content_rect.position
	picture.size = content_rect.size


func _on_resize() -> void:
	_fit_picture()
	_sample_current("resize")


func _set_focus(value: bool) -> void:
	focused = value
	_sample_current("focus_in" if value else "focus_out")


# Window, texture and Camera3D share this one inverse transform. The right and
# bottom bounds are exclusive, like an OS client rectangle.
func map_pointer(window_xy: Vector2) -> Dictionary:
	# A fractional last row/column below half a pixel has no visible fragment.
	var raster_rect := Rect2(content_rect.position, content_rect.size.round())
	if not content_rect.has_point(window_xy) or not raster_rect.has_point(window_xy):
		return {"content_xy": null, "xz": null}
	var content_xy := (window_xy - content_rect.position) * CANVAS_SIZE / content_rect.size
	var camera: Camera3D = room.camera
	var hit = FLOOR.intersects_ray(camera.project_ray_origin(content_xy), camera.project_ray_normal(content_xy))
	if hit == null:
		return {"content_xy": [content_xy.x, content_xy.y], "xz": null}
	return {"content_xy": [content_xy.x, content_xy.y], "xz": [hit.x, hit.z]}


func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if event is InputEventMouseMotion:
		_inspect_pointer(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_inspect_pointer(event.position, "click")
	elif event is InputEventKey and event.pressed and not event.echo and focused:
		match event.keycode:
			KEY_G:
				gates_open = not gates_open
				room.set_gates_open(gates_open)
			KEY_D:
				diagnostics = not diagnostics
				room.set_diagnostics(diagnostics)
			KEY_H:
				hud.next_sample()
			KEY_P:
				_sample_current("sample")
			KEY_F8:
				if not capture_dir.is_empty():
					_capture()


func _sample_current(label: String) -> void:
	_inspect_pointer(get_viewport().get_mouse_position(), label)


func _inspect_pointer(window_xy: Vector2, label := "") -> void:
	var mapped := map_pointer(window_xy)
	var valid: bool = focused and mapped.xz != null
	if valid:
		last_valid_xz = mapped.xz
		hud.set_reticle(Vector2(mapped.content_xy[0], mapped.content_xy[1]))
		if label == "click":
			accepted_clicks += 1
	var mode := Input.MOUSE_MODE_HIDDEN if valid else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
	if input_log and not label.is_empty():
		var client := get_window().size
		print("P2B_INPUT ", JSON.stringify({
			"event": label, "engine_ms": Time.get_ticks_msec(), "focus": focused,
			"window_size": [client.x, client.y], "window_xy": [window_xy.x, window_xy.y],
			"content_rect": [content_rect.position.x, content_rect.position.y, content_rect.size.x, content_rect.size.y],
			"content_xy": mapped.content_xy, "xz": mapped.xz if valid else null,
			"valid": valid, "last_valid_xz": last_valid_xz, "accepted_clicks": accepted_clicks,
			"gates_open": gates_open, "diagnostics": diagnostics, "hud_sample": hud.sample_index,
			"alt_down": Input.is_key_pressed(KEY_ALT), "tab_down": Input.is_key_pressed(KEY_TAB),
			"left_down": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		}))


func _show_cursor() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	_show_cursor()


func _capture() -> void:
	capture_number += 1
	var filename := "%02d.png" % capture_number
	var path := capture_dir.path_join(filename)
	if FileAccess.file_exists(path):
		push_error("P2-B capture file already exists: " + filename)
		return
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(path)
	if error == OK:
		print("P2B_CAPTURE ", filename)
	else:
		push_error("P2-B capture failed: " + error_string(error))
