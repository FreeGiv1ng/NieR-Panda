extends Node

const SessionSeed := preload("res://tools/p4_g/playtest.gd")
const SAMPLE := "res://docs/evidence/p4-g-r01/checkpoint/win30/lock-six/write/commit-0000000000000003.bin.gz"


func _ready() -> void:
	var game := SessionSeed.create_from_record(SAMPLE,"CP-03",6)
	if game != null:
		add_child(game)
