extends "res://tools/p5_wave2/route.gd"

# Isolated sensitivity test. Observe natural contacts, but immediately forfeit
# only the actual graze gain on this test account. No production switch.
var forfeited := 0.0
var contacts := 0


func energy_event(receipt: Dictionary) -> void:
	super.energy_event(receipt)
	if receipt.kind == "graze" and receipt.accepted:
		contacts += 1
		forfeited += receipt.actual
		s.resources.energy = receipt.before


func play() -> bool:
	var passed := await super.play()
	return check("隔离对照，放弃所有擦弹收益仍能完成", passed and contacts > 0 and forfeited > 0
		and flow.slot_info().state == "completed", {"contacts":contacts, "forfeited":forfeited, "actions":abilities})
