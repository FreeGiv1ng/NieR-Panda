extends Node

const Review := preload("res://tools/p4_g/playtest.gd")
@export_range(5,6,1) var capacity := 5


func _ready() -> void:
	launch.call_deferred()


func launch() -> void:
	var game := Review.create_campaign(capacity)
	if game == null:
		get_tree().quit(1)
		return
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	queue_free()
