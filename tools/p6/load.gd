extends SceneTree


func _initialize() -> void:
	var input := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	var count := 0
	var failures := []
	while not input.eof_reached():
		var path := input.get_line()
		if path.is_empty():
			continue
		var resource := ResourceLoader.load("res://" + path)
		if resource == null or (resource is AudioStream and resource.get_length() <= 0.0) \
				or (resource is PackedScene and not resource.can_instantiate()):
			failures.append(path)
		count += 1
	print(JSON.stringify({"loaded":count, "failed":failures}))
	quit(int(count == 0 or not failures.is_empty()))
