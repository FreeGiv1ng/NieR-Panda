extends Control

# 静态显示试样，仅用于 P2-B 画面验收。
const HEALTH_SAMPLES := [5, 3, 1]
const ENERGY_SAMPLES := [1.0, 0.58, 0.13]
const FRAME := Color("#343a34")
const FULL := Color("#e9e5d8")
const EMPTY := Color("#555b52")
const ENERGY := Color("#88a99b")

var sample_index := 0
var reticle := Vector2.ZERO
var has_reticle := false


func next_sample() -> void:
	sample_index = (sample_index + 1) % HEALTH_SAMPLES.size()
	queue_redraw()


func set_reticle(point: Vector2) -> void:
	reticle = point
	has_reticle = true
	queue_redraw()


func _draw() -> void:
	var bar := Rect2(size.x * 0.5 - 92.0, size.y - 48.0, 184.0, 8.0)
	for slot in range(5):
		var cell := Rect2(bar.position + Vector2(slot * 38.0, -26.0), Vector2(32, 16))
		draw_rect(cell, FRAME)
		draw_rect(cell.grow(-2.0), FULL if slot < HEALTH_SAMPLES[sample_index] else EMPTY)
	draw_rect(bar, FRAME)
	var fill := bar.grow(-2.0)
	draw_rect(fill, EMPTY)
	fill.size.x *= ENERGY_SAMPLES[sample_index]
	draw_rect(fill, ENERGY)
	if has_reticle:
		for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var inner: Vector2 = reticle.round() + direction * 5.0
			var outer: Vector2 = reticle.round() + direction * 13.0
			draw_line(inner - direction, outer + direction, FULL, 4.0)
			draw_line(inner, outer, FRAME, 2.0)
