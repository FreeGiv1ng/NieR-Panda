extends "res://tools/p4_b/window_sampler.gd"

var _loads := []
var _rebuilds := []
var _repaint_tick := -1
var _repaint := {}
var _current_combat: WeakRef
var recovery_drawn := false

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_instance_valid(_game) or not _game.session.active():
		return
	var session = _game.session
	if not _current_combat or _current_combat.get_ref() != session.combat:
		_current_combat = weakref(session.combat)
		session.combat.resolved.connect(_on_combat)
	if _last_card != "R3" or _screens:
		return
	var white := 0
	var enemies := 0
	var rotating := 0
	for shot in session.combat.shots.values():
		if shot.faction == "player":
			white += 1
		else:
			enemies += 1
		if shot.get("source_key","") == "R3.N03-R":
			rotating += 1
	_loads.append([_tick, _last_state, white, enemies, rotating,session.combat.last_step_usec,
		session.last_view_usec,session.grid.revision,session.mission.progress(),session.grid.remaining("R3.A").size()])
	if _repaint_tick == _tick:
		_rebuilds.append({"tick":_tick,"event":_repaint,"view_sync_us":session.last_view_usec,
			"combat_step_us":session.combat.last_step_usec})

func _on_combat(event: Dictionary) -> void:
	if event.type == "reinfection":
		_repaint_tick = _tick + 1
		_repaint = event.duplicate(true)

func _drawn() -> void:
	if _last_card == "STORY" and not recovery_drawn:
		for release: Dictionary in _releases:
			if release.card == "R3":
				recovery_drawn = true
				if _screens:
					_images["STORY-CP01-restored"] = get_viewport().get_texture().get_image().save_png(_folder.path_join("STORY-CP01-restored.png"))
				break
	if not _screens or _last_card!="R3" or not _game.session.active():
		super._drawn()
		return
	var session = _game.session
	var vitals = _game.get_node("Vitals")
	var key := ""
	if not _game.ui.page.is_empty():
		key = "R3-" + _game.ui.page
	elif _repaint_tick>0 and _tick<=_repaint_tick+4:
		key = "R3-reinfection"
	elif vitals._warning:
		key = "R3-warning"
	elif session.combat.shots.size()>=26:
		key = "R3-crossfire"
	else:
		key = "R3-%s-%d" % [_last_state,roundi(session.mission.progress())]
	if not _images.has(key):
		_images[key] = get_viewport().get_texture().get_image().save_png(_folder.path_join(key+".png"))

func finish() -> void:
	super.finish()
	if _screens: return
	_csv("r3-load.csv","route_tick,phase,player_shots,enemy_shots,rotating_residuals,combat_step_us,view_sync_us,grid_revision,percent,west_cells",_loads)
	var output := FileAccess.open(_folder.path_join("rebuild.json"),FileAccess.WRITE)
	output.store_line(JSON.stringify(_rebuilds,"  ",true,true))
