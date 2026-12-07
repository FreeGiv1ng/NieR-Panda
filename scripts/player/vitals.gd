extends Control

const Session := preload("res://scripts/core/game_session.gd")
const T := preload("res://scripts/combat/tuning.gd")
const Style := preload("res://scripts/ui/purge_style.gd")
const FRAME := Color("#343a34")
const FULL := Color("#e9e5d8")
const EMPTY := Color("#555b52")
const ENERGY := Color("#88a99b")

var session: Session
var formal := false
var _hp := -1
var _max_hp := -1
var _energy := -1.0
var _room := ""
var _progress := -1.0
var _tenths := -1
var _wave := Vector2i.ZERO
var _warning := false
var _boss_life := Vector2i.ZERO
var _boss_phase := 0
var _shielded := false
var _waiting_protector := false
var _impact := 0.0
var _recovery := 0.0
var _charge := 0.0
var _drift := 0.0
var _rapid := false
var _generation := -1


func _ready() -> void:
	if formal:
		session.lifecycle.connect(_on_lifecycle)


func _on_lifecycle(kind: StringName, _id: int, generation: int, _sequence: int, _step: int, _seconds: float) -> void:
	if kind == &"session_ready":
		_generation = generation
		_impact = 0.0
		_recovery = 0.0
		_charge = 0.0
		_drift = 0.0
		_rapid = false
		session.combat.resolved.connect(_combat_effect)
		session.resources.recorded.connect(_energy_effect)


func _combat_effect(event: Dictionary) -> void:
	match event.type:
		"damage": _impact = 0.64 if event.hp == 1 else 0.24
		"function_claimed": _recovery = 0.36


func recovery_feedback(kind: StringName, generation: int, _at: float, detail: Dictionary) -> void:
	if kind == &"checkpoint_committed" and generation == _generation and detail.restored_hp > 0:
		_recovery = 0.36


func _energy_effect(row: Dictionary) -> void:
	if row.generation != _generation or row.actual <= 0.0:
		return
	if row.kind == "natural":
		_drift = 0.17
		_rapid = row.combat_seconds < 0.0001
	elif row.kind in ["supply", "graze", "checkpoint_reset"]:
		_charge = 0.28


func _process(delta: float) -> void:
	visible = is_instance_valid(session) and session.active()
	if not visible:
		return
	var card := str(session.card)
	var progress := session.grid.progress(card) if card == "R3" else 0.0
	var tenths := -1
	if not formal and card == "R5" and not session.side_capacity and is_finite(session.mission.deadline):
		tenths = ceili(maxf(0.0, session.mission.deadline - session.logic_seconds) * 10)
	var warning := card == "R3" and session.mission.status == "active" and session.grid.infected("R3.S") and session.mission.next_spread - session.logic_seconds <= session.mission.spread_warning
	var wave := Vector2i(session.mission.wave_index, session.mission.wave_total) if session.mission.status == "active" else Vector2i.ZERO
	var boss = session.boss if card == "B" else null
	var life := Vector2i.ZERO
	var phase := 0
	var shield := false
	var waiting := false
	if boss != null and session.mission.status == "active":
		life = Vector2i(session.combat.targets["PANDA CORE"].hp,boss.max_hp)
		phase = boss.phase
		shield = boss.shielded()
		waiting = shield and session.combat.targets["PANDA CORE"].waiting_source
	if formal and maxf(maxf(_impact, _recovery), maxf(_charge, _drift)) > 0:
		_impact = maxf(_impact - delta, 0.0)
		_recovery = maxf(_recovery - delta, 0.0)
		_charge = maxf(_charge - delta, 0.0)
		_drift = maxf(_drift - delta, 0.0)
		queue_redraw()
	if life != _boss_life or phase != _boss_phase or shield != _shielded or waiting != _waiting_protector:
		_boss_life = life
		_boss_phase = phase
		_shielded = shield
		_waiting_protector = waiting
		queue_redraw()
	if _hp != session.combat.hp or _max_hp != session.combat.max_hp or _energy != session.resources.energy or card != _room or progress != _progress or tenths != _tenths or warning != _warning or wave != _wave:
		_hp = session.combat.hp
		_max_hp = session.combat.max_hp
		_energy = session.resources.energy
		_room = card
		_progress = progress
		_tenths = tenths
		_wave = wave
		_warning = warning
		queue_redraw()


func _draw() -> void:
	var bar := Rect2(size.x * 0.5 - 92.0, size.y - 48.0, 184.0, 8.0)
	var cells_left := (size.x - (38 * _max_hp - 6)) * 0.5
	for slot in _max_hp:
		var cell := Rect2(Vector2(cells_left + slot * 38.0, bar.position.y - 26.0), Vector2(32, 16))
		draw_rect(cell, FRAME)
		draw_rect(cell.grow(-2.0), FULL if slot < _hp else EMPTY)
		if formal and _impact > 0.0 and (slot == _hp or (_hp == 1 and slot == 0)):
			var color := Color("#ff9b7f")
			color.a *= minf(1.0, _impact * 4.0)
			draw_rect(cell.grow(1.0), color, false, 2.0)
		if formal and _recovery > 0.0 and slot < _hp:
			var color := Color("#ccffdc")
			color.a *= minf(1.0, _recovery * 4.0)
			draw_rect(cell.grow(-1.0), color, false, 2.0)
	draw_rect(bar, FRAME)
	var fill := bar.grow(-2.0)
	draw_rect(fill, EMPTY)
	fill.size.x *= clampf(_energy / T.ENERGY_MAX, 0.0, 1.0)
	if fill.size.x > 0.0:
		draw_rect(fill, ENERGY.lerp(Color("#d7f4ae"), clampf(_charge * 4.0, 0.0, 1.0)))
		if formal and _drift > 0.0:
			var alpha := 0.7 if _rapid else 0.42
			var length := minf(fill.size.x, 9.0 if _rapid else 4.0)
			draw_rect(Rect2(fill.end.x - length, fill.position.y, length, fill.size.y), Color(0.85, 0.99, 0.88, alpha))
	if formal:
		_draw_mission()
		return
	if _boss_phase > 0:
		var meter := Rect2(size.x*0.5-210,50,420,11)
		var names := ["CORE ACTIVE","ACCESS DENIED","CRITICAL ERROR"]
		var title := "PANDA CORE  /  " + str(names[_boss_phase-1])
		if _shielded:
			title += "  ·  保护中"
		draw_string_outline(ThemeDB.fallback_font,Vector2(meter.position.x,39),title,
			HORIZONTAL_ALIGNMENT_CENTER,420,20,5,FRAME)
		draw_string(ThemeDB.fallback_font,Vector2(meter.position.x,39),title,HORIZONTAL_ALIGNMENT_CENTER,420,20,FULL)
		draw_rect(meter,FRAME)
		var remaining := meter.grow(-2)
		remaining.size.x *= float(_boss_life.x)/_boss_life.y
		draw_rect(remaining,FULL if _shielded else Color("#cb826d"))
	elif _room == "R3":
		var meter := Rect2(size.x * 0.5 - 130.0, 35.0, 260.0, 9.0)
		draw_rect(meter, FRAME)
		var fraction := meter.grow(-2)
		fraction.size.x *= _progress
		draw_rect(fraction, ENERGY)
		if _warning:
			draw_string(ThemeDB.fallback_font, Vector2(meter.position.x, 70), "传播将至", HORIZONTAL_ALIGNMENT_CENTER, 260, 17, FRAME)
	elif _wave.y > 0:
		draw_string(ThemeDB.fallback_font, Vector2(size.x * 0.5 - 90, 52),
			"波次 %d / %d" % [_wave.x, _wave.y], HORIZONTAL_ALIGNMENT_CENTER, 180, 26, FRAME)
	elif _room == "R5" and _tenths >= 0:
		draw_string(ThemeDB.fallback_font, Vector2(size.x * 0.5 - 90, 52),
			"%.1f s" % (float(_tenths) / 10.0), HORIZONTAL_ALIGNMENT_CENTER, 180, 28, FRAME)


func _draw_mission() -> void:
	if _boss_phase > 0:
		var meter := Rect2(size.x * 0.5 - 310, 61, 620, 13)
		var names := ["CORE ACTIVE", "ACCESS DENIED", "CRITICAL ERROR"]
		var title := "PANDA CORE  /  " + str(names[_boss_phase - 1])
		if _shielded:
			title += "  ·  保护者待部署" if _waiting_protector else "  ·  核心受保护"
		_meter_text(title, 44, 620, 23)
		_meter(meter, float(_boss_life.x) / _boss_life.y, FULL if _shielded else Color("#cb826d"))
	elif _room == "R3":
		var meter := Rect2(size.x * 0.5 - 144, 61, 288, 11)
		var title := "净化进度  %d%%" % roundi(_progress * 100.0)
		if _warning:
			title += "  ·  即将再感染"
		_meter_text(title, 44, 420, 23)
		_meter(meter, _progress, ENERGY)
	elif _wave.y > 0:
		var task := "数据节点守护" if _room == "R5" else "容量支线清剿"
		_meter_text("%s   ·   波次 %d / %d" % [task, _wave.x, _wave.y], 48, 430, 24)


func _meter(rect: Rect2, ratio: float, color: Color) -> void:
	draw_rect(rect, FRAME)
	var fill := rect.grow(-2.0)
	fill.size.x *= clampf(ratio, 0.0, 1.0)
	if fill.size.x > 0.0:
		draw_rect(fill, color)


func _meter_text(value: String, y: float, width: float, font_size: int) -> void:
	var at := Vector2((size.x - width) * 0.5, y)
	draw_string_outline(Style.body(), at, value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 5, FRAME)
	draw_string(Style.body(), at, value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, FULL)
