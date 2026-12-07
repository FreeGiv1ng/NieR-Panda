extends "res://tools/p4_h/route.gd"


func take_real_hit(card: String) -> bool:
	var before: int = s.combat.hp
	for i in 720:
		if s.combat.hp<before:
			break
		await tick()
	return check(card+" 真实受击损失 1 HP",s.card==StringName(card) and s.combat.hp==before-1,where())


func wait_battle(card: String) -> bool:
	if not await super.wait_battle(card):
		return false
	if card=="R2":
		return await take_real_hit(card)
	return true


func station(index: int) -> bool:
	var before: int = s.combat.hp
	if not await super.station(index):
		return false
	return check("H-0%d 实际一次性 +1"%index,s.combat.hp==before+1 and s.grid.function_state("H-0%d"%index)=="spent",where())


func play() -> bool:
	connect_main()
	return await campaign_entry() and await transfer() and await take_real_hit("R1") \
		and await r1(false) and await r2("zero") and await prepare_r3() and await load_and_retry()
