extends Node


func _ready() -> void:
	var game = load("res://scenes/game/campaign.tscn").instantiate()
	game.slot_directory = "user://p4-h-playtest".path_join(Crypto.new().generate_random_bytes(16).hex_encode())
	add_child(game)
