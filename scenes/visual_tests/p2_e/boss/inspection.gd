extends "res://scenes/visual_tests/p2_b/inspection.gd"

const Profiles := preload("res://scenes/visual_tests/p2_e/room_profiles.gd")
const Scan := preload("res://scenes/visual_tests/p2_e/boss/scan.gd")
const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
const CLEANER := preload("res://assets/models/p2_c/cleaner.tscn")
const SPHERE := preload("res://assets/models/p2_c/sphere.tscn")
const SHOTS := [preload("res://assets/projectiles/p2_c/player.tscn"),
	preload("res://assets/projectiles/p2_c/y.tscn"), preload("res://assets/projectiles/p2_c/n.tscn")]
const BOSS_AT := Vector3(0, 0, -2)
const PLAYER_AT := Vector3(0, 0, 10)
const TARGETS := [PLAYER_AT, Vector3(13, 0, 10.6), Vector3(-7, 0, -10.8)]
const VIEWS := ["XL / 68°", "Front", "Side", "Three-quarter"]
const STATES := ["I / CORE ACTIVE", "II / Awaiting source", "II / Source online", "II / Released", "III / CRITICAL ERROR"]
const SAMPLES := ["Start", "Front", "Left", "Right", "Behind", "Rear tangent", "Inside / diagnostic",
	"Rear / 4.8", "First-look tangent / 2.49"]
const PROBE_LENGTH := 2.4

var boss: Node3D
var cleaner: Node3D
var compare_sphere: Node3D
var source: Node3D
var rounds: Array[Node3D] = []
var transfer := Fragments.new()
var scan := Scan.new()
var ring := MeshInstance3D.new()
var xl_transform: Transform3D
var state_index := 0
var view_index := 0
var sample_index := 0
var target_index := 0
var lineup := false
var scanning := false
var probing := false
var playing := true
var clip_time := 0.0
var effect_time := 0.0
var rear_tangent := 0.0


func _ready() -> void:
	super._ready()
	stage.remove_child(room)
	room.free()
	room = Profiles.create(3)
	room.name = "Room"
	stage.add_child(room)
	xl_transform = room.camera.transform
	boss = _place(preload("res://assets/boss/panda_core.tscn"), BOSS_AT)
	cleaner = _place(CLEANER, PLAYER_AT)
	compare_sphere = _place(SPHERE, Vector3(-5.6, 0, BOSS_AT.z))
	source = _place(SPHERE, Vector3(-8, 0, -4))
	for shot in SHOTS:
		rounds.append(_place(shot, Vector3.ZERO))
	room.add_child(transfer)
	# The XL camera resolves the original M chips at only ~2 pixels. Keep the
	# inherited cool and graphite palette, with a slightly larger local batch.
	transfer.configure(&"transfer", 12, Color("#65696a"), Color("#8ca7b4"), 0.17, 0.14, 193)
	room.add_child(scan)
	scan.configure(boss)
	rear_tangent = _rear_contact()
	_build_guide()
	select_state(0)
	select_sample(0)


func _place(asset: PackedScene, at: Vector3) -> Node3D:
	var object := asset.instantiate() as Node3D
	room.add_child(object)
	object.position = at
	return object


# Find the translation at which CLEANER's real XZ mesh footprint touches the rear
# of the reference disk. For a projected edge q=(x,z), t=z+sqrt(r²-x²)
# is the translation -Z at contact. The interior maximum has x=r*s/sqrt(1+s²)
# for edge slope s. A corner-only bound would miss contact on a flat rear edge.
func _rear_contact() -> float:
	var radius: float = _reference_radius()
	var contact := radius
	for piece: MeshInstance3D in cleaner.find_children("*", "MeshInstance3D", true, false):
		var local := cleaner.global_transform.affine_inverse() * piece.global_transform
		var faces := piece.mesh.get_faces()
		for face in range(0, faces.size(), 3):
			for i in 3:
				var a := local * faces[face + i]
				var b := local * faces[face + (i + 1) % 3]
				contact = maxf(contact, a.z + sqrt(radius * radius - a.x * a.x))
				if not is_equal_approx(a.x, b.x):
					var slope := (b.z - a.z) / (b.x - a.x)
					var x_peak := radius * slope / sqrt(1.0 + slope * slope)
					if x_peak > minf(a.x, b.x) and x_peak < maxf(a.x, b.x):
						contact = maxf(contact, a.z + slope * (x_peak - a.x)
								+ sqrt(radius * radius - x_peak * x_peak))
	return contact


func _reference_radius() -> float:
	return boss.get_node("Reference/MovementBlock").get_meta("reference_radius")


func _build_guide() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#456f75")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var annulus := ImmediateMesh.new()
	annulus.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat)
	for i in range(97):
		var phi := TAU * i / 96.0
		var radial := Vector3(cos(phi), 0, sin(phi))
		for delta_radius in [-0.025, 0.025]:
			annulus.surface_add_vertex(radial * (_reference_radius() + float(delta_radius)))
	annulus.surface_end()
	ring.name = "MovementReferenceGuide"
	ring.mesh = annulus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(ring)
	ring.position = BOSS_AT + Vector3.UP * 0.023
	set_guides(false)


func set_guides(enabled: bool) -> void:
	ring.visible = enabled
	_update_help()


func select_state(index: int) -> void:
	stop_scan()
	state_index = index
	boss.call("set_visual_state", index)
	source.visible = index == 2
	effect_time = 0.31
	sample_effects(effect_time)
	_update_help()


func sample_effects(seconds: float) -> void:
	effect_time = seconds
	if state_index != 2 or not is_instance_valid(source) or not source.is_visible_in_tree():
		transfer.sample(1.0, Vector3.ZERO, Vector3.ZERO)
		return
	var target: Vector3 = boss.get_node("Reference/HitRegion").global_position
	transfer.sample(fposmod(seconds, 0.80) / 0.63, source.global_position + Vector3.UP * 0.43, target)


func select_view(index: int) -> void:
	view_index = index
	var camera: Camera3D = room.camera
	camera.transform = xl_transform
	if index != 0:
		var center := BOSS_AT + Vector3.UP * 2.25
		var offset: Vector3 = [Vector3.ZERO, Vector3(0, 0.40, 11),
			Vector3(11, 0.40, 0), Vector3(4.0, 9.0, 5.8)][index]
		camera.position = center + offset
		camera.look_at(center)
	hud.visible = index == 0
	_update_help()


func select_sample(index: int) -> void:
	stop_scan()
	stop_probe()
	lineup = false
	sample_index = index
	_arrange()
	_update_help()


func set_lineup(enabled: bool) -> void:
	stop_scan()
	stop_probe()
	lineup = enabled
	_arrange()
	_update_help()


func _arrange() -> void:
	compare_sphere.visible = lineup
	for shot in rounds:
		shot.show()
		shot.rotation.y = -PI * 0.5
	if lineup:
		cleaner.position = BOSS_AT + Vector3.LEFT * 3.6
		for i in rounds.size():
			rounds[i].position = BOSS_AT + Vector3([3.6, 5.0, 6.5][i], 0.58, 0)
		return
	var offsets := [PLAYER_AT - BOSS_AT, Vector3.BACK * 3.3, Vector3.LEFT * 3.3,
		Vector3.RIGHT * 3.3, Vector3.FORWARD * 3.3, Vector3.FORWARD * rear_tangent,
		Vector3.FORWARD * 1.05, Vector3.FORWARD * 4.8, Vector3.FORWARD * 2.49]
	var offset: Vector3 = offsets[sample_index]
	cleaner.position = BOSS_AT + offset
	for i in rounds.size():
		# Shared flight height and spacing. Overview keeps a clean official battlefield.
		var radial := offset.rotated(Vector3.UP, [-0.53, 0.53, 1.05][i])
		rounds[i].position = BOSS_AT + radial + Vector3.UP * 0.58
		rounds[i].visible = sample_index != 0


func start_scan(index: int = 0) -> void:
	select_sample(0)
	select_state(4)
	target_index = index
	scanning = true
	playing = true
	sample_scan(0.0)
	_update_help()


func sample_scan(seconds: float) -> void:
	var lock_at: Vector3 = TARGETS[target_index]
	# In a direct seek, sample the lock instant before placing the moving observer.
	if seconds >= Scan.LOCK and (not scan.locked or seconds < scan.last_time):
		scan.reset_preview()
		scan.sample(Scan.LOCK, lock_at)
	var side := Vector3.LEFT if lock_at.x > 0.0 else Vector3.RIGHT
	cleaner.position = lock_at + side * minf(maxf(seconds - Scan.LOCK, 0.0) * 2.25, 3.4)
	scan.sample(seconds, cleaner.global_position)
	clip_time = seconds


func stop_scan() -> void:
	if scanning:
		scan.reset_preview()
		scanning = false
		_arrange()
		_update_help()


func start_probe() -> void:
	stop_scan()
	lineup = false
	_arrange()
	probing = true
	playing = true
	sample_probe(0.0)
	_update_help()


func sample_probe(seconds: float) -> void:
	clip_time = seconds
	for i in rounds.size():
		# Three parallel passes stagger the closest approaches. No physical contact test.
		var x: float = (seconds - [0.72, 1.00, 1.48][i]) * [16.0, 5.0, 5.0][i]
		rounds[i].position = BOSS_AT + Vector3(x, 0.58, [-1.25, -1.80, -2.45][i])
		rounds[i].visible = absf(x) < 14.0


func stop_probe() -> void:
	if probing:
		probing = false
		_arrange()
		_update_help()


func _process(delta: float) -> void:
	if not playing:
		return
	if state_index == 2:
		sample_effects(effect_time + delta)
	if scanning:
		if clip_time >= 4.5:
			start_scan(target_index)
		else:
			sample_scan(clip_time + delta)
	elif probing:
		sample_probe(fposmod(clip_time + delta, PROBE_LENGTH))


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		super._input(event)
		return
	if not is_node_ready() or not focused or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			select_state(event.keycode - KEY_1)
		KEY_TAB:
			select_view((view_index + 1) % VIEWS.size())
		KEY_LEFT, KEY_RIGHT:
			select_sample(posmod(sample_index + (1 if event.keycode == KEY_RIGHT else -1), SAMPLES.size()))
		KEY_L:
			set_lineup(not lineup)
		KEY_G:
			set_guides(not ring.visible)
		KEY_B:
			start_scan(target_index)
		KEY_T:
			start_scan((target_index + 1) % TARGETS.size())
		KEY_P:
			if probing:
				stop_probe()
			else:
				start_probe()
		KEY_SPACE:
			playing = not playing
			_update_help()
		KEY_ESCAPE:
			select_state(0)
			select_view(0)
			select_sample(0)
			set_guides(false)
			playing = true
			_update_help()
		KEY_F1:
			$Controls.visible = not $Controls.visible


func _update_help() -> void:
	var mode: String = "Scale lineup" if lineup else SAMPLES[sample_index]
	if scanning:
		mode = "B05 / " + ["center", "corner", "far side"][target_index]
	elif probing:
		mode = "Projectile passes"
	if not playing:
		mode += " / paused"
	var title := "%s     %s     %s" % [VIEWS[view_index], STATES[state_index], mode]
	get_window().title = "NieR:Panda | PANDA CORE R1 | " + title
	$Controls.text = title + "\n1–5  State     Tab  View     ← →  Position     L  Scale     G  Radius\nB  Replay B05     T  Aim     P  Passes     Space  Pause     Esc  Reset     F1  Help"
