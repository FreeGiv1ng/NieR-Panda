extends RefCounted


static func run(tree: SceneTree, game: Node) -> void:
	game.audio.halt()
	game.music.halt()
	# Fixed-fps replays can advance simulation much faster than the mixer.
	var until := Time.get_ticks_msec() + 120
	while Time.get_ticks_msec() < until:
		await tree.process_frame
