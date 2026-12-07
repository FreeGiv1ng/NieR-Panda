extends Control

const Session := preload("res://scripts/core/game_session.gd")
const T := preload("res://scripts/combat/tuning.gd")
const FRAME := Color("#343a34")
const FULL := Color("#e9e5d8")
const EMPTY := Color("#555b52")
const ENERGY := Color("#88a99b")

var session: Session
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


func _process(_delta: float) -> void:
	visible = is_instance_valid(session) and session.active()
	if not visible:
		return
	var card := str(session.card)
	var progress := session.grid.progress(card) if card == "R3" else 0.0
	var tenths := -1
	if card == "R5" and not session.side_capacity and is_finite(session.mission.deadline):
		tenths = ceili(maxf(0.0, session.mission.deadline - session.logic_seconds) * 10)
	var warning := card == "R3" and session.mission.status == "active" and session.grid.infected("R3.S") and session.mission.next_spread - session.logic_seconds <= session.mission.spread_warning
	var wave := Vector2i(session.mission.wave_index, session.mission.wave_total) if session.mission.status == "active" else Vector2i.ZERO
	var boss = session.boss if card == "B" else null
	var life := Vector2i.ZERO
	var phase := 0
	var shield := false
	if boss != null and session.mission.status == "active":
		life = Vector2i(session.combat.targets["PANDA CORE"].hp,boss.max_hp)
		phase = boss.phase
		shield = boss.shielded()
	if life != _boss_life or phase != _boss_phase or shield != _shielded:
		_boss_life = life
		_boss_phase = phase
		_shielded = shield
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
	draw_rect(bar, FRAME)
	var fill := bar.grow(-2.0)
	draw_rect(fill, EMPTY)
	fill.size.x *= clampf(_energy / T.ENERGY_MAX, 0.0, 1.0)
	draw_rect(fill, ENERGY)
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
