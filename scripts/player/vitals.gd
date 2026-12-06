extends Control

const Session := preload("res://scripts/core/game_session.gd")
const T := preload("res://scripts/combat/tuning.gd")
const FRAME := Color("#343a34")
const FULL := Color("#e9e5d8")
const EMPTY := Color("#555b52")
const ENERGY := Color("#88a99b")

var session: Session
var _hp := -1
var _energy := -1.0


func _process(_delta: float) -> void:
	visible = is_instance_valid(session) and session.active()
	if visible and (_hp != session.combat.hp or _energy != session.resources.energy):
		_hp = session.combat.hp
		_energy = session.resources.energy
		queue_redraw()


func _draw() -> void:
	var bar := Rect2(size.x * 0.5 - 92.0, size.y - 48.0, 184.0, 8.0)
	for slot in T.BASE_HP:
		var cell := Rect2(bar.position + Vector2(slot * 38.0, -26.0), Vector2(32, 16))
		draw_rect(cell, FRAME)
		draw_rect(cell.grow(-2.0), FULL if slot < _hp else EMPTY)
	draw_rect(bar, FRAME)
	var fill := bar.grow(-2.0)
	draw_rect(fill, EMPTY)
	fill.size.x *= clampf(_energy / T.ENERGY_MAX, 0.0, 1.0)
	draw_rect(fill, ENERGY)
