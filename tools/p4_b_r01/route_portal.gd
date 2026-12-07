extends "res://tools/p4_b/route.gd"

## Repeat the four-room route and press the real interaction key on arrival.
## The complete route and its existing combat assertions run after the probe.
func transfer() -> bool:
	if not await super.transfer():
		return false
	var generation: int = s.generation
	var fingerprint: String = flow.slot_info().fingerprint
	var receipts := []
	var collect := func(kind, _generation, _seconds, _detail):
		receipts.append(kind)
	flow.resolved.connect(collect)
	key(KEY_E)
	await tick()
	flow.resolved.disconnect(collect)
	return check("E on R1 arrival cannot start a reverse P-01 transfer",
		s.card == &"R1" and flow.phase == "battle" and s.generation == generation
		and not s.suspended and flow.slot_info().fingerprint == fingerprint
		and not receipts.has(&"transfer_departure") and not receipts.has(&"transfer_arrival"),
		{"where":where(), "events":receipts, "generation":s.generation, "slot":fingerprint})
