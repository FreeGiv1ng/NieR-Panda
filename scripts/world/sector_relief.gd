extends Node3D

# One packed surface per room. Only the shader uniforms are instance-local.
const RELIEF := preload("res://assets/sector/relief.gdshader")
const FRAMES := preload("res://scripts/world/infection_config.gd")
const FINALE := preload("res://scripts/presentation/final_purge.gd")
const PLATES := {
	"T1":preload("res://assets/sector/scan.res"),
	"T2":preload("res://assets/sector/scan.res"),
	"STORY":preload("res://assets/sector/story.res"),
	"R1":preload("res://assets/sector/data.res"),
	"R2":preload("res://assets/sector/data.res"),
	"R3":preload("res://assets/sector/network.res"),
	"REST":preload("res://assets/sector/rest.res"),
	"R4":preload("res://assets/sector/process.res"),
	"R5":preload("res://assets/sector/guard.res"),
	"R5-S":preload("res://assets/sector/annex.res"),
	"R6":preload("res://assets/sector/defense.res"),
	"ACCESS":preload("res://assets/sector/access.res"),
	"B":preload("res://assets/sector/core.res")
}
const BASE := {"SCAN":0x778885ff,"DATA":0x45505eff,"PROCESS":0x3e4a49ff,"CORE":0x15131dff}

var panels := {}
var targets := {}
var values := {}
var _revision := -1
var _last_time := -1.0
var _last_guard := Vector2(-1,-1)
var _phase := -1
var _ending := false

func setup(rooms: Array) -> void:
	for room_id: String in rooms:
		var panel := MeshInstance3D.new()
		var mat := ShaderMaterial.new()
		mat.shader = RELIEF
		panel.mesh = PLATES[room_id]
		panel.material_override = mat
		panel.position = FRAMES.origin(room_id)
		panel.name = room_id
		panel.extra_cull_margin = 3.0
		add_child(panel)
		panels[room_id] = mat

func _coverage(grid, id: String) -> float:
	# Only visible tile area. This is intentionally separate from R3 scoring.
	var total := 0
	var left := 0
	for zone_id: String in grid.zones:
		var zone: Dictionary = grid.zones[zone_id]
		if zone.room == id and not zone.original.is_empty():
			total += zone.original.size()
			left += grid.remaining(zone_id).size()
	return 1.0 - float(left)/total if total else 1.0

func sample(session, last_integrity: int) -> void:
	if _ending: return
	var grid = session.grid
	var seconds: float = session.logic_seconds
	var dt := maxf(0.0,seconds-_last_time)
	var first := _last_time < 0.0
	if first or grid.revision != _revision:
		_revision = grid.revision
		for id: String in panels:
			var target := Vector2(0.0, float(grid.room_terminal(id) == "success"))
			if id in ["R1","R2","R3","REST"]:
				target.x = _coverage(grid,id)
			targets[id] = target
	if first or dt > 0.0:
		_last_time = seconds
		for id: String in panels:
			var mat: ShaderMaterial = panels[id]
			mat.set_shader_parameter("clock_s",seconds)
			if not first and values[id] == targets[id]: continue
			var v: Vector2 = targets[id] if first else values[id].move_toward(targets[id],dt*1.25)
			values[id] = v
			mat.set_shader_parameter("clean",v.x)
			mat.set_shader_parameter("done",v.y)
	if panels.has("R5"):
		var here: bool = session.card == &"R5"
		var guard := Vector2(session.mission.integrity if here else last_integrity,
				float(here and session.mission.guard_running()))
		if guard != _last_guard:
			panels.R5.set_shader_parameter("integrity",guard.x/6.0)
			panels.R5.set_shader_parameter("drive",guard.y)
			_last_guard = guard
	if panels.has("B"):
		var phase: int = session.boss.phase if session.boss != null else 0
		if phase != _phase:
			panels.B.set_shader_parameter("drive",phase/3.0)
			_phase = phase

func restore(progress: float) -> void:
	# Only called by the locked victory sequence, including its skip path.
	_ending = true
	for mat: ShaderMaterial in panels.values():
		mat.set_shader_parameter("clock_s",maxf(0.0,_last_time)+FINALE.BREAKDOWN*progress)
		mat.set_shader_parameter("restored",smoothstep(0.06,0.81,progress))
