extends "res://tools/p4_g_r01/route.gd"


func selected_itinerary() -> String:
	return {"abandon02":"skip_both","abandon03":"skip_third","retry02":"capacity"}[OS.get_cmdline_user_args()[3]]


func play() -> bool:
	watch_saves()
	mode = "main"
	var args := OS.get_cmdline_user_args()
	match args[3]:
		"abandon02":
			write_failure_at = "CP-02"
			abandon_failed_write = true
		"abandon03":
			write_failure_at = "CP-03"
			abandon_failed_write = true
		"retry02":
			write_failure_at = "CP-02"
		_:
			return false
	return await campaign_to_boundary()
