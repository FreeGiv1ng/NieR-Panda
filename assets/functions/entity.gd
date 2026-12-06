extends Node3D

# Visuals take an external state and an event-local clock. No timers, contacts or gameplay values.
const Geo := preload("res://assets/functions/geometry.gd")
const POLLUTION := preload("res://assets/infection/ground.tres")
const STATES := {
	"file": ["infected", "partial", "cleansed", "restored"],
	"repair": ["infected", "conditional", "ready", "full", "success", "spent"],
	"checkpoint": ["ready", "success", "skipped", "failed", "active"],
	"crystal": ["locked", "unlocked", "ready", "success", "spent"],
	"guardian": ["intact", "hit", "low", "destroyed", "stable"],
	"portal": ["locked", "ready", "transit", "arrived"],
}
const COLORS := {
	"shell": "#e9e7da", "paper": "#fff9e8", "fold": "#a8b7b4",
	"graphite": "#474d50", "trim": "#859393", "ink": "#305e60",
	"live": "#59b6a4", "soft": "#b6f1d7", "amber": "#cb9852",
	"fault": "#ad5954", "off": "#6a7270",
}
static var palette: Dictionary = {}
var kind := ""
var state := ""
var compact := false
var integrity := 6
var body: Node3D
var moving: Node3D
var face: MeshInstance3D
var lamps: Array[MeshInstance3D] = []
var segments: Array[MeshInstance3D] = []
var badges: Dictionary = {}
var feedback: Node3D


func configure(entity_kind: String, use_compact: bool = false) -> void:
	assert(STATES.has(entity_kind))
	if is_instance_valid(body):
		body.free()
	lamps.clear()
	segments.clear()
	badges.clear()
	moving = null
	face = null
	if palette.is_empty():
		for key in COLORS:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(COLORS[key])
			mat.roughness = 0.77
			mat.metallic_specular = 0.23
			palette[key] = mat
	kind = entity_kind
	compact = use_compact and kind == "checkpoint"
	body = _group(self, "Assembly")
	feedback = _group(body, "Event")
	match kind:
		"file": _file()
		"repair": _repair()
		"checkpoint": _checkpoint()
		"crystal": _crystal()
		"guardian": _guardian()
		"portal": _portal()
	set_state(STATES[kind][0])

func _group(parent: Node3D, label: String, at := Vector3.ZERO) -> Node3D:
	var g := Node3D.new()
	g.name = label
	g.position = at
	parent.add_child(g)
	return g

func _piece(parent: Node3D, label: String, mesh: Mesh, at: Vector3, color: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = label
	m.mesh = mesh
	m.material_override = palette[color]
	m.position = at
	parent.add_child(m)
	return m

func _deck(p: Node3D, n: String, pos: Vector3, w: float, d: float, h: float, color: String, c := 0.09) -> MeshInstance3D:
	return _piece(p,n,Geo.plate(Geo.rectangle(w,d,c),h,minf(0.02,h*0.25)),pos,color)

func _stroke(p: Node3D, n: String, a: Vector2, b: Vector2, y: float, w: float, color: String, h := 0.022) -> MeshInstance3D:
	var m := (a+b)*0.5
	var obj := _deck(p,n,Vector3(m.x,y,m.y),w,a.distance_to(b)+w*0.50,h,color,w*0.3)
	obj.rotation.y = atan2(b.x-a.x,b.y-a.y)
	return obj

func _cylinder(p: Node3D, label: String, at: Vector3, r: float, h: float, color: String, sides := 24) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = sides
	mesh.rings = 0
	mesh.height = h
	mesh.bottom_radius = r
	mesh.top_radius = r
	return _piece(p, label, mesh, at + Vector3.UP*h*0.5, color)

func _badge(label: String, p: Node3D, at := Vector3.ZERO) -> Node3D:
	var g := _group(p, label, at)
	badges[label] = g
	return g

func _v(p: Node3D, z: float, y: float, span: float, color: String) -> void:
	_stroke(p,"WingL",Vector2(-span,z+span*0.78),Vector2(0,z),y,span*0.33,color)
	_stroke(p,"WingR",Vector2(0,z),Vector2(span,z+span*0.78),y,span*0.33,color)

func _cross(p: Node3D, y: float, size: float, width: float, color: String) -> void:
	_deck(p,"CrossX",Vector3(0,y,0),size,width,0.022,color,0.016)
	_deck(p,"CrossZ",Vector3(0,y+0.002,0),width,size,0.022,color,0.016)

func _file() -> void:
	moving = _group(body, "Folio", Vector3(0,0.49,0))
	moving.rotation_degrees = Vector3(22,-9,0)
	var sheet := PackedVector2Array([Vector2(-0.54,-0.69),Vector2(0.19,-0.69),Vector2(0.54,-0.34),
			Vector2(0.54,0.65),Vector2(0.48,0.71),Vector2(-0.54,0.71)])
	_piece(moving,"Spine",Geo.plate(sheet,0.075),Vector3(0,-0.04,0),"graphite")
	_piece(moving,"Sheet",Geo.plate(sheet,0.065),Vector3(0,0.038,0),"paper")
	# Leave a chip-free paper margin, a broad spine at left and the creased corner exposed.
	var stain := PackedVector2Array([Vector2(-0.32,-0.45),Vector2(0.12,-0.45),Vector2(0.43,-0.16),
			Vector2(0.43,0.43),Vector2(0.28,0.55),Vector2(-0.36,0.52)])
	face = _piece(moving,"SurfaceContamination",Geo.plate(stain,0.013,0.003),Vector3(0,0.103,0),"graphite")
	var dog_ear := PackedVector2Array([Vector2(0.17,-0.68),Vector2(0.52,-0.33),Vector2(0.17,-0.33)])
	_piece(moving,"TurnedCorner",Geo.plate(dog_ear,0.055),Vector3(0,0.103,0),"fold")
	_stroke(moving,"Crease",Vector2(0.17,-0.66),Vector2(0.17,-0.35),0.162,0.055,"paper")
	for i in 3:
		var z := 0.02+i*0.155
		_stroke(moving,"Line%d"%i,Vector2(-0.37,z),Vector2(0.24-i*0.097,z),0.118,0.052,"ink")
	_deck(moving,"Index",Vector3(-0.29,0.109,-0.45),0.21,0.11,0.018,"trim",0.015)
	for i in 3:
		_deck(feedback,"Lift%d"%i,Vector3(-0.34+0.34*i,0,0.50),0.19,0.075,0.065,"soft",0.025)

# The platforms share an open foundation; their working surfaces and instruments differ.
func _platform(w: float, d: float) -> void:
	_deck(body,"Plinth",Vector3.ZERO,w,d,0.085,"graphite",0.23)
	_deck(body,"Rim",Vector3(0,0.078,0),w-0.06,d-0.06,0.09,"shell",0.21)
	face = _deck(body,"WorkSurface",Vector3(0,0.164,0),w-0.31,d-0.22,0.04,"fold",0.16)
	for side in [-1,1]:
		var at := Vector3(side*(w*0.5-0.12),0.14,-0.06)
		_deck(body,"RailFoot%d"%side,at,0.30,d*0.73,0.18,"graphite")
		_deck(body,"Support%d"%side,at+Vector3.UP*0.14,0.25,d*0.60,0.28,"shell")
		lamps.append(_deck(body,"Strip%d"%side,at+Vector3.UP*0.42,0.12,d*0.45,0.028,"live",0.025))

func _repair() -> void:
	_platform(2.10,1.67)
	_deck(body,"Medallion",Vector3(0,0.21,0),0.97,0.97,0.036,"graphite",0.18)
	var g := _badge("Cross",body)
	_cross(g,0.25,0.72,0.208,"paper")
	var bars := _badge("Wait",body)
	for x in [-0.15,0.15]:
		_deck(bars,"Hold",Vector3(x,0.26,0),0.12,0.58,0.043,"amber",0.025)
	var full := _badge("Reserve",body)
	# Three filled blocks underline the retained cross.
	for i in 3:
		_deck(full,"Cell%d"%i,Vector3((i-1)*0.21,0.215,0.60),0.16,0.105,0.026,"ink",0.02)
	var empty := _badge("Used",body)
	_deck(empty,"Flat",Vector3(0,0.26,0),0.49,0.10,0.025,"trim",0.02)
	for i in 2:
		var pulse := _group(feedback,"Plus%d"%i,Vector3(0,0,0))
		_cross(pulse,0,0.64-i*0.15,0.16,"live" if i==0 else "soft")

func _checkpoint() -> void:
	moving = _group(body,"SnapshotStack")
	# CP-03 is a shallow ground inlay. It has no upright pedestal or collision.
	if compact:
		body.scale = Vector3(0.74,0.28,0.70)
	_deck(body,"Recess",Vector3.ZERO,1.58,1.35,0.07,"graphite",0.17)
	for i in 3:
		var y := 0.09 + i*0.165
		var at := Vector3(0.047*i-0.05,y,0.13-i*0.107)
		var plate := _group(moving,"Snapshot%d"%i,at)
		_deck(plate,"Frame",Vector3.ZERO,1.31,0.91,0.083,"shell",0.085)
		_deck(plate,"Band",Vector3(0,0.081,0.29),0.89,0.075,0.011,"ink",0.01)
	face = _deck(moving,"TopInset",Vector3(0.048,0.507,-0.18),0.83,0.54,0.024,"graphite",0.06)
	var prompt := _badge("Prompt",moving)
	for x in [-0.18,0.18]:
		_deck(prompt,"Slot",Vector3(x,0.537,-0.18),0.107,0.30,0.024,"paper",0.015)
	var ok := _badge("Verified",moving)
	_stroke(ok,"Tick1",Vector2(-0.26,-0.14),Vector2(-0.07,0.0),0.539,0.102,"soft")
	_stroke(ok,"Tick2",Vector2(-0.07,0.0),Vector2(0.30,-0.34),0.539,0.102,"soft")
	var fail := _badge("Rejected",moving)
	_stroke(fail,"SlashA",Vector2(-0.20,-0.34),Vector2(0.20,0),0.539,0.11,"fault")
	_stroke(fail,"SlashB",Vector2(0.20,-0.34),Vector2(-0.20,0),0.541,0.11,"fault")
	var skip := _badge("Bypass",moving)
	_stroke(skip,"Dash",Vector2(-0.24,-0.18),Vector2(0.24,-0.18),0.539,0.11,"amber")
	for i in 3:
		lamps.append(_deck(body,"Index%d"%i,Vector3((i-1)*0.27,0.075,0.56),0.18,0.10,0.022,"live",0.015))
	_deck(feedback,"Scanline",Vector3(0,0.59,0),1.14,0.076,0.018,"soft",0.015)

func _crystal() -> void:
	var base := _cylinder(body,"Socket",Vector3.ZERO,0.54,0.083,"graphite",8)
	base.rotation.y = PI/8
	_cylinder(body,"Seat",Vector3(0,0.082,0),0.415,0.09,"shell",8)
	for i in 4:
		var angle := i*PI/2
		var arm := _group(body,"Collector%d"%i)
		arm.rotation.y = angle
		_deck(arm,"Cap",Vector3(0,0.14,0.40),0.20,0.28,0.09,"ink",0.06)
		var ray := _group(feedback,"Beam%d"%i)
		ray.rotation.y = angle
		_deck(ray,"Data",Vector3(0,0,0.54),0.105,0.29,0.08,"live",0.02)
	moving = _group(body,"Octahedron",Vector3(0,1.02,0))
	face = _piece(moving,"Facet",Geo.crystal(0.49,0.66,0.46),Vector3.ZERO,"paper")
	var band := _piece(moving,"Equator",Geo.crystal(0.508,0.067,0.052),Vector3.ZERO,"ink")
	band.position.y = 0.003

func _guardian() -> void:
	_cylinder(body,"Foot",Vector3.ZERO,0.74,0.16,"graphite")
	_cylinder(body,"BaseFlange",Vector3(0,0.15,0),0.70,0.13,"shell")
	moving = _group(body,"Processor")
	_cylinder(moving,"Barrel",Vector3(0,0.27,0),0.56,0.72,"shell")
	for i in 8:
		var foot := _group(moving,"ServiceModule%d"%i)
		foot.rotation.y = i*TAU/8
		_deck(foot,"Module",Vector3(0,0.41,0.555),0.13,0.14,0.42,"trim",0.033)
	_cylinder(moving,"Collar",Vector3(0,0.97,0),0.72,0.11,"graphite")
	_cylinder(moving,"Crown",Vector3(0,1.08,0),0.68,0.06,"shell")
	_cylinder(moving,"CoreWell",Vector3(0,1.135,0),0.36,0.04,"graphite",8)
	face = _piece(moving,"DataCore",Geo.crystal(0.287,0.26,0.08),Vector3(0,1.25,0),"live")
	var latch := _badge("Latched", moving, Vector3(0,1.29,0))
	# The top core seats under two ivory clamps only on previewed task success.
	for side in [-1,1]:
		_deck(latch,"Clamp%d"%side,Vector3(side*0.135,0,0),0.087,0.46,0.047,"paper",0.025)
	for i in 6:
		var angle := (i-0.5)*TAU/6
		var outline := PackedVector2Array()
		for radii in [[0.41,0.09],[0.635,0.09],[0.635,0.51],[0.635,0.95],[0.41,0.95],[0.41,0.51]]:
			var phi := angle+float(radii[1])
			outline.append(Vector2(sin(phi),cos(phi))*float(radii[0]))
		var segment := _piece(moving,"Integrity%d"%(i+1),Geo.plate(outline,0.051,0.006),Vector3.UP*1.145,"live")
		segments.append(segment)
	for i in 6:
		var chip := _deck(feedback,"FaultChip%d"%i,Vector3.ZERO,0.19,0.10,0.09,"trim" if i%2 else "graphite",0.02)
		chip.rotation.y = i*2.40

func _portal() -> void:
	_platform(2.31,2.12)
	face.material_override = palette.trim
	for side in [-1,1]:
		var at := Vector3(side*0.98,0.52,-0.50)
		_deck(body,"Terminal%d"%side,at,0.25,0.48,0.29,"graphite",0.06)
		_deck(body,"Top%d"%side,at+Vector3.UP*0.27,0.28,0.42,0.08,"paper",0.06)
	var arrows := _badge("Direction",body)
	for z in [-0.56,-0.07,0.41]:
		_v(arrows,z,0.216,0.47,"ink")
	var lock := _badge("Closed",body)
	for z in [-0.24,0.24]:
		_deck(lock,"Bar",Vector3(0,0.218,z),0.99,0.15,0.025,"amber",0.03)
	for i in 3:
		var cue := _group(feedback,"Flow%d"%i)
		_v(cue,0,0.255,0.48,"soft")

func set_state(next: String, count: int = 6) -> void:
	assert(STATES[kind].has(next), "%s: unknown exhibit state %s" % [kind,next])
	state = next
	integrity = clampi(count,0,6)
	for key in badges:
		badges[key].visible = false
	feedback.visible = false
	match kind:
		"file":
			face.material_override = POLLUTION if state in ["infected","partial"] else palette.paper
			face.visible = state in ["infected","partial"]
			feedback.visible = state == "cleansed"
		"repair":
			face.material_override = POLLUTION if state == "infected" else palette.fold
			badges.Cross.visible = state in ["infected","ready","success","full"]
			badges.Wait.visible = state == "conditional"
			badges.Reserve.visible = state == "full"
			badges.Used.visible = state == "spent"
			feedback.visible = state == "success"
			_set_lamps("live" if state in ["ready","full","success"] else "off")
		"checkpoint":
			badges.Prompt.visible = state == "ready"
			badges.Verified.visible = state in ["active","success"]
			badges.Bypass.visible = state == "skipped"
			badges.Rejected.visible = state == "failed"
			feedback.visible = state == "success"
			_set_lamps("live" if state in ["active","success"] else ("fault" if state == "failed" else "trim"))
		"crystal":
			moving.visible = state != "spent"
			face.material_override = palette.trim if state == "locked" else palette.paper
			moving.get_node("Equator").material_override = palette.off if state == "locked" else palette.ink
			feedback.visible = state in ["unlocked","success"]
		"guardian":
			for i in segments.size():
				segments[i].material_override = palette["amber" if state == "low" else "live"] if i < integrity else palette.graphite
			face.material_override = palette.off if state == "destroyed" else (palette.amber if state == "low" else palette.live)
			badges.Latched.visible = state == "stable"
			feedback.visible = state == "destroyed"
		"portal":
			badges.Closed.visible = state == "locked"
			badges.Direction.visible = state != "locked"
			_set_lamps("amber" if state == "locked" else "live")
			feedback.visible = state in ["transit","arrived"]
	sample(0.0)

func _set_lamps(key: String) -> void:
	for lamp in lamps:
		lamp.material_override = palette[key]

func sample(seconds: float) -> void:
	var t := maxf(seconds,0.0)
	var lift := sin(t*2.5)*0.038
	var phase := clampf(t/0.72,0,1)
	var arc := sin(phase*PI)
	match kind:
		"file":
			moving.position.y = 0.49+lift
			feedback.position.y = 0.52+phase*0.59
			feedback.scale = Vector3.ONE*maxf(0.001,arc)
		"repair":
			for i in feedback.get_child_count():
				var k := clampf((t-i*0.19)/0.71,0,1)
				var pulse := feedback.get_child(i) as Node3D
				pulse.position.y = 0.28+k*0.95
				pulse.scale = Vector3.ONE*maxf(0.001,sin(k*PI))
		"checkpoint":
			for i in 3:
				var plate := moving.get_child(i) as Node3D
				plate.position.x = 0.047*i-0.05
				if state == "success":
					plate.position.x += (i-1)*0.16*arc
				if state == "failed":
					plate.position.x += 0.145*sin(phase*TAU*1.5)*arc*(i%2*2-1)
			feedback.position.z = lerpf(0.40,-0.58,phase)
			feedback.scale.x = maxf(0.001,arc)
		"crystal":
			moving.position.y = 0.66 if state == "locked" else 1.02+lift
			moving.rotation.y = 0.22 if state == "locked" else 0.22+0.25*sin(t*1.6)
			if state == "success":
				var s := 1.0-smoothstep(0.15,0.78,t)
				moving.scale = Vector3.ONE*maxf(0.001,s)
				moving.position.y += 0.33*(1.0-s)
			else:
				moving.scale = Vector3.ONE
			var inward := 1.68-1.48*phase
			feedback.position.y = 0.22+phase*0.88
			feedback.scale = Vector3(inward,maxf(0.001,arc),inward)
			if state == "unlocked":
				feedback.visible = t < 0.72
		"guardian":
			moving.position = Vector3.ZERO
			moving.scale = Vector3.ONE
			if state == "hit":
				moving.position.x = sin(phase*TAU)*arc*0.12
			elif state == "low":
				moving.rotation.y = 0.035*sin(t*6.0)
				face.position.x = 0.052*sin(t*6.0)
			elif state == "destroyed":
				var collapse := smoothstep(0.0,0.60,t)
				moving.scale.y = lerpf(1.0,0.26,collapse)
				moving.rotation.y = collapse*0.22
			if state != "low":
				face.position.x = 0
			face.position.y = 1.12 if state == "stable" else 1.25
			if state not in ["low","destroyed"]:
				moving.rotation.y = 0
			for i in feedback.get_child_count():
				var angle := i*TAU/6+0.24
				var radius := lerpf(0.38,0.76+0.13*(i%2),phase)
				feedback.get_child(i).position = Vector3(cos(angle)*radius,0.045+0.74*(1.0-phase)+arc*0.20,sin(angle)*radius)
		"portal":
			for i in feedback.get_child_count():
				var k := fposmod(t*1.12+i/3.0,1.0)
				var cue := feedback.get_child(i) as Node3D
				cue.position.z = 0.64-1.39*k
				cue.scale.x = maxf(0.001,sin(k*PI))


