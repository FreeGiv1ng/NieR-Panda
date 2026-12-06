extends "res://tools/p3_f/chain_checks.gd"

# Run the unchanged main route up to its required CP-03 transaction.
# The existing fixture blocks the real candidate-file open in our test slot.
func store_cp(id: String) -> bool:
	if id == "CP-03":
		(flow.store as Obstruction).armed = true
	return await super.store_cp(id)
