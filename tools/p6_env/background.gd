extends "res://tools/p6/performance.gd"

# Keep the real swap chain, audio driver, frame fence and viewport dimensions.
# The upstream harness centers its window just before this first capture.
func _capture(label: String) -> void:
	if label == "02-settings":
		root.position = Vector2i(6000,4000)
		root.unfocusable = true
	await super._capture(label)
