extends "res://tools/p4_b/window_sampler.gd"

var _deployment: WeakRef
var _combat: WeakRef
var _loads := []
var _events := []
var _restores := []
var _blocked_tick := -100
var _last_failed_card := ""


func start(game: Node, folder: String, screenshots: bool) -> void:
	super.start(game, folder, screenshots)
	game.flow.resolved.connect(_recovery_event)


func _recovery_event(kind: StringName, generation: int, at: float, detail: Dictionary) -> void:
	if kind == &"checkpoint_restored":
		_restores.append({"tick":_tick, "generation":generation, "at":at, "detail":detail.duplicate(true),
			"timing":_game.flow.restore_metrics.duplicate(true), "from_failed_room":_last_failed_card})


func _deploy_event(event: Dictionary) -> void:
	_events.append({"tick":_tick + 1, "event":event.duplicate(true)})


func _combat_event(event: Dictionary) -> void:
	if event.type == "target_hit" and event.get("protected",false):
		_blocked_tick = _tick + 1
		_events.append({"tick":_blocked_tick, "event":event.duplicate(true)})


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_instance_valid(_game) or not _game.session.active() or _last_card != "R4":
		return
	var session = _game.session
	if session.combat.failed:
		_last_failed_card = _last_card
	if not _combat or _combat.get_ref() != session.combat:
		_combat = weakref(session.combat)
		session.combat.resolved.connect(_combat_event)
	var deploy = session.deployment
	if deploy == null:
		return
	if not _deployment or _deployment.get_ref() != deploy:
		_deployment = weakref(deploy)
		deploy.changed.connect(_deploy_event)
	if _screens:
		return
	var white := 0
	for shot in session.combat.shots.values():
		if shot.faction == "player":
			white += 1
	var children := 0
	for source in deploy.sources.values():
		children += source.children.size()
	_loads.append([_tick, session.generation, _last_state, deploy.room_count, children, deploy.pending.size(),
		white, session.combat.shots.size() - white, session.last_enemy_view_usec, session.combat.last_step_usec])


func _drawn() -> void:
	if not _screens:
		super._drawn()
		return
	if not is_instance_valid(_game) or not _game.session.active():
		return
	var session = _game.session
	var key := ""
	if _last_card == "REST" and not _restores.is_empty() and _last_failed_card == "R4":
		key = "REST-after-R4-failure"
	elif _last_card == "REST" and not _game.ui.page.is_empty():
		key = "REST-" + _game.ui.page
	elif _last_card == "LINK-04" and session.room.get_node("Cleaner").position.distance_to(Vector3(-3,0,0)) <= 1.1:
		key = "LINK-04-H03"
	elif _last_card == "R4" and session.deployment != null:
		if _tick - _blocked_tick <= 4:
			key = "R4-protected-impact"
		elif not session.deployment._markers.is_empty():
			key = "R4-copy-warning"
		elif session.deployment.room_count >= 2 and session.mission.status == "active":
			key = "R4-full-budget"
		elif _card_steps > 2:
			key = "R4-" + _last_state
	if not key.is_empty() and not _images.has(key):
		_images[key] = get_viewport().get_texture().get_image().save_png(_folder.path_join(key + ".png"))
	elif _last_card in ["REST","R4","LINK-04"]:
		super._drawn()


func finish() -> void:
	super.finish()
	_game.flow.resolved.disconnect(_recovery_event)
	if not _screens:
		_csv("r4-load.csv","route_tick,generation,phase,created,live_children,pending,player_shots,enemy_shots,enemy_view_us,combat_step_us",_loads)
	var output := FileAccess.open(_folder.path_join("r4-events.json"), FileAccess.WRITE)
	output.store_line(JSON.stringify({"events":_events, "restores":_restores}, "  ", true, true))
