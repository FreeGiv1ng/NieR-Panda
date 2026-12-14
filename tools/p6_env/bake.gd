extends SceneTree

# Original low reliefs, in room coordinates. Y is the top of each extrusion.
# Bake offline so no per-module nodes or geometry construction enter play.
const OUTPUT := "res://assets/sector/"
const LETTERS := {
	"S":[31,16,16,31,1,1,31], "C":[31,16,16,16,16,16,31],
	"A":[31,17,17,31,17,17,17], "N":[17,25,25,21,19,19,17],
	"D":[30,17,17,17,17,17,30], "T":[31,4,4,4,4,4,4],
	"P":[31,17,17,31,16,16,16], "R":[31,17,17,31,20,18,17],
	"O":[31,17,17,17,17,17,31], "E":[31,16,16,30,16,16,31],
	"0":[31,17,17,17,17,17,31], "1":[4,12,4,4,4,4,14],
	"2":[31,1,1,31,16,16,31], "3":[31,1,1,15,1,1,31],
	"4":[17,17,17,31,1,1,1]
}
const INK := 0x222e33
const STEEL := 0x526265
const SILVER := 0x96a7a5
const IVORY := 0xdadbd1
const ICE := 0x8edace
const BRASS := 0xc09560
const COAL := 0x211d29
const RUST := 0xd66350

var pts := PackedVector3Array()
var ns := PackedVector3Array()
var cs := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var indices := PackedInt32Array()
var motion := Vector2.ZERO
var detail := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for spec in [["scan", 8.5, 6.5], ["story", 6.5, 4.5],
			["data",11.5,8.5], ["network",13.5,10.5], ["rest",8.5,6.5],
			["process",11.5,8.5], ["guard",11.5,8.5], ["annex",11.5,8.5],
			["defense",13.5,10.5], ["access",7.5,5.5], ["core",15.5,12.5]]:
		rng.seed = 3417
		for side in [-1,1]:
			var edge: float = spec[1]
			var d: float = spec[2]
			match spec[0]:
				"scan","story": scanner(side,edge,d)
				"data","rest","network": stacks(side,edge,d)
				"guard","annex","process","defense":
					if (spec[0]=="guard" and side>0) or (spec[0]=="annex" and side<0):
						bridge(side,edge)
					else:
						processors(side,edge,d,side<0 or spec[0]=="annex")
				"access","core": rift(side,edge,d)
		if not bake(spec[0]):
			quit(1)
			return
	quit()

func bake(label: String) -> bool:
	var mesh := ArrayMesh.new()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = pts
	data[Mesh.ARRAY_NORMAL] = ns
	data[Mesh.ARRAY_COLOR] = cs
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = uv2
	data[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.resource_name = "PURGE / " + label
	print(label, "  ", indices.size()/3, " triangles  ", mesh.get_aabb())
	var result := ResourceSaver.save(mesh,OUTPUT+label+".res",ResourceSaver.FLAG_COMPRESS)
	for buffer in [pts,ns,cs,uv,uv2,indices]:
		buffer.clear()
	return result == OK

func anim(kind:=0, phase:=0.0, a:=0.0, b:=0.0) -> void:
	motion = Vector2(kind,phase)
	detail = Vector2(a,b)

func face(points: PackedVector3Array, normal: Vector3, color: Color) -> void:
	var first := pts.size()
	pts.append_array(points)
	for i in points.size():
		ns.append(normal)
		cs.append(color)
		uv.append(motion)
		uv2.append(detail)
		if i>=2:
			indices.append(first)
			indices.append(first+i-1)
			indices.append(first+i)

func prism(path: PackedVector2Array, top: float, h: float, rgb: int) -> void:
	var tint := Color.hex((rgb<<8)|255)
	var cap := PackedVector3Array()
	for p in path:
		cap.append(Vector3(p.x,top,p.y))
	face(cap,Vector3.UP,tint)
	if h <= 0.0: return
	for i in path.size():
		var a := cap[i]
		var b := cap[(i+1)%path.size()]
		var drop := Vector3.DOWN*h
		face([a,a+drop,b+drop,b],Vector3.UP.cross(b-a).normalized(),tint)

func block(x: float,z: float,y: float,w: float,d: float,h: float,col: int,cut:=0.0) -> void:
	var a := x-w*0.5
	var b := x+w*0.5
	var c := z-d*0.5
	var e := z+d*0.5
	var k := minf(cut,minf(w,d)*0.42)
	if k<=0.0:
		prism([Vector2(a,c),Vector2(b,c),Vector2(b,e),Vector2(a,e)],y,h,col)
	else:
		prism([Vector2(a+k,c),Vector2(b-k,c),Vector2(b,c+k),Vector2(b,e-k),
			Vector2(b-k,e),Vector2(a+k,e),Vector2(a,e-k),Vector2(a,c+k)],y,h,col)

func band(center: Vector2,r: float,w: float,angle: float,arc: float,y: float,h: float,col: int) -> void:
	# Bound chord deviation by the outer radius, including the solid dial hubs.
	var slices := maxi(1,ceili(arc*sqrt((r+w)/0.048)))
	for i in slices:
		var a := Vector2.from_angle(angle+arc*i/slices)
		var b := Vector2.from_angle(angle+arc*(i+1)/slices)
		prism([center+a*r,center+a*(r+w),center+b*(r+w),center+b*r],y,h,col)

# Cut-metal lettering replaces floating UI; only one legend per bank.
func badge(x: float,z: float,scale: float,title: String,accent: int) -> void:
	anim()
	var pitch := scale*0.090
	var w := (title.length()*6+4)*pitch
	block(x,z,-0.74,w+0.18,1.28*scale,0.45,INK,0.16)
	block(x,z,-0.713,w,1.15*scale,0.035,0x344046,0.1)
	block(x,z+0.54*scale,-0.70,w-0.24,0.05,0,accent)
	for i in title.length():
		var char_id := title[i]
		if char_id==" ": continue
		for row in 7:
			var bits: int = LETTERS[char_id][row]
			var start := -1
			for col in 6:
				if col<5 and (bits & (16>>col)):
					if start<0: start=col
				elif start>=0:
					var mid := 6*i+2.5+(start+col-1)*0.5
					block(x-w/2+pitch*mid,z+pitch*(row-3),-0.69,
						pitch*(col-start),pitch*1.01,0,accent if i<2 else IVORY)
					start=-1

func scanner(side: int,e: float,d: float) -> void:
	var k := d/6.5
	var x := side*(e+4.05*k)
	var center := Vector2(x,-0.15)
	anim()
	block(x,0,-3.35,6.96*k,2*d+1,1.7,0x818f8e,0.36)
	for j in [-1,1]:
		block(x,j*d*0.79,-2.4,6.68*k,2.67*k,1.2,0xbec9c6,0.23)
		for i in 9:
			block(x+(i-4)*0.62*k,j*d*0.79,-2.22,0.34*k,1.42*k,0.35,SILVER,0.06)
		block(x,j*d*0.93,-2.13,5.8*k,0.15,0.36,IVORY)
	band(center,0.04,3.2*k,0,TAU,-2.61,0.54,STEEL)
	for i in 4:
		var a := i*PI/2+0.04
		band(center,2.88*k,0.65*k,a,1.49,-1.39,1.54,0xc9d3ce)
		band(center,2.60*k,0.11*k,a,1.49,-1.58,0.65,ICE)
	for i in 40:
		var a := TAU*i/40.0
		band(center,2.16*k,(0.32 if i%5==0 else 0.14)*k,a,0.036,-1.94,0.12,IVORY)
	band(center,0.01,1.86*k,0,TAU,-2.23,0.36,INK)
	band(center,0.05,1.18*k,0,TAU,-1.89,0.25,0x667f80)
	band(center,0.02,0.63*k,0,TAU,-1.54,0.45,IVORY)
	band(center,0.08,0.28*k,0,TAU,-1.48,0.08,0x6cb7ac)
	anim(1,side,x,center.y)
	for i in [0,1]:
		band(center,1.48*k,0.26*k,i*PI,2.18,-1.65,0.31,0xb4c8c5)
		band(center,1.48*k,0.26*k,i*PI+2.21,0.29,-1.65,0.3,ICE)
	block(x+side*1.52*k,center.y,-1.35,1.77*k,0.095,0.08,ICE)
	anim()
	for j in [0,1]:
		block(side*(e+0.46+j*0.19),0,-1.52,0.09,2*d+3,0.28,0x869998)
	anim(2,0.0,d,1.0)
	block(side*(e+0.56),0,-1.4,0.32,1.3*k,0.12,ICE)
	if side<0: badge(x,-d*0.84,k,"01 SCAN",ICE)
	else:
		anim()
		for i in 5:
			block(x+(i-2)*0.8*k,-d*0.84,-1.77,0.58*k,1.13*k,0.5,IVORY)
			anim(3,i*0.12)
			block(x+(i-2)*0.8*k,-d*0.84,-1.71,0.32*k,0.55*k,0.06,ICE)
			anim()

func stacks(side: int,e: float,d: float) -> void:
	var k := d/8.5
	var x := side*(e+4.98*k)
	anim()
	block(x,0,-4.1,7.2*k,2*d+1.6,1.7,0x455360,0.44)
	# Three vertical lanes carry file blocks in opposing directions.
	for i in 3:
		var bx := side*(e+(1.04+i*0.32)*k)
		block(bx,0,-1.37,0.18*k,2*d+2,2.85,0x697b88)
		anim(2,i*0.31,d,-1.0 if i==1 else 1.0)
		block(bx,0,-1.26,0.12*k,1.22,0.11,0x86c8dc)
		anim()
	for i in 3:
		var z := (i-1)*5.58*k
		var xx: float = x+side*[-0.18,0.42,-0.07][i]*k
		var delta := (2-i)*0.21 if side<0 else i*0.21
		block(xx,z,-3.69,5.7*k,5.23*k,0.73,INK,0.36)
		for j in 5:
			var y := -3.28+j*0.45+delta
			var f := float(i*5+j)/15.0
			var bx := xx+side*(j%2)*0.09
			var bz := z+(j-2)*0.14*k
			anim(4,f,side,j/4.0)
			block(bx,bz,y,4.91*k,3.65*k,0.29,0xb1c1c6 if j==4 else 0x889da9,0.23)
			block(bx-side*1.18*k,bz-1.90*k,y,1.79*k,0.56*k,0.29,0xa6b6bc,0.13)
			block(bx+side*0.3*k,bz+1.82*k,y-0.09,2.5*k,0.05,0.09,INK)
			if j==4:
				for n in 3:
					var w: float = [2.6,3.0,1.74][n]*k
					block(bx-1.64*k+w/2,bz+(n-1)*0.43*k,y+0.015,w,0.15*k,0,0x647b89)
				anim(5,f,side,1.0)
				block(bx+1.79*k,bz,y+0.035,0.26*k,2.56*k,0.04,ICE)
		for j in 12:
			var r := rng.randf_range(0.15,0.42)*k
			anim(6,rng.randf(),side)
			block(xx+side*rng.randf_range(-1.68,1.65)*k,z+rng.randf_range(-0.73,1.73)*k,
				-0.58+delta,r,r,r,0x45505d if j%6 else 0xad7363)
	anim()
	if side<0: badge(x,-d*0.90,0.97*k,"02 DATA",0x98d5e1)

func bridge(side: int,e: float) -> void:
	# One half of the cable trunk under the R5 lateral bridge.
	anim()
	for i in 3:
		var bx := side*(e+0.53+i*0.66)
		block(bx,0,-2.9,0.57,18.6,2.2,0x3d5154)
		block(bx,0,-2.76,0.14,18.6,0.17,0x8d8669)
		anim(2,i*0.28,8.3,side)
		block(bx,0,-2.61,0.15,1.66,0.15,ICE)
		anim()
	for j in [-1,1]:
		for i in 4:
			var h: float = j*(3.3+1.34*i)
			block(side*(e+1.16),h,-1.96,2.15,0.73,0.95,STEEL,0.12)
			block(side*(e+1.16),h,-1.91,1.4,0.12,0.06,BRASS)

func processors(side: int,e: float,d: float,legend: bool) -> void:
	var k := d/8.5
	var x := side*(e+4.74*k)
	anim()
	block(x,0,-3.76,7.4*k,d*2+2,2.0,INK,0.46)
	for i in 5:
		var bx := side*(e+(0.57+0.32*i)*k)
		block(bx,0,-1.86,0.23*k,d*2+2.4,2.15,0x576565)
		block(bx,0,-1.79,0.105*k,d*2+2.4,0.1,0x9b8661)
		anim(2,0.17*i,d,side if i%2 else -side)
		block(bx,0,-1.72,0.116*k,1.62*k,0.09,ICE)
		anim()
	for i in 6:
		var z := (i-2.5)*2.84*k
		block(x+side*0.14,z,-2.89,5.45*k,2.62*k,1.24,STEEL,0.16)
		block(x+side*0.14,z,-2.59,5.22*k,2.38*k,0.4,INK,0.15)
		for j in 2:
			var bx := x+side*(j*2.55-1.16)*k
			var t := (i*0.15+j*0.5)*TAU
			anim(7,t,i,j)
			block(bx,z,-1.74,2.24*k,1.99*k,1.01,0x687772,0.19)
			block(bx,z,-1.49,2.10*k,1.81*k,0.32,0x9b9f8c,0.13)
			block(bx,z,-1.45,1.76*k,1.38*k,0.11,0x3e5050,0.12)
			for n in 5:
				block(bx+(n-2)*0.30*k,z,-1.32,0.143*k,1.02*k,0.21,0x888d7c)
			anim(8,t,i,j)
			block(bx,z+0.819*k,-1.43,1.61*k,0.104*k,0.08,BRASS)
		anim()
		for j in [-1,1]:
			block(x-side*2.52*k,z+j*0.37*k,-1.69,0.54*k,0.25*k,0.6,BRASS)
	if legend: badge(x,-d*0.917,k,"03 PROCESS",BRASS)

func rift(side: int,e: float,d: float) -> void:
	var k := d/12.5
	var center := Vector2(0,0)
	anim()
	# A broken annulus centred on the arena, with deep red seams below its plates.
	var angle := 0.0 if side>0 else PI
	for j in 4:
		var rad := e+(1.0+j*2.48)*k
		var n := 7+j*2
		var span := (1.23+0.065*j)/n
		for i in n:
			var a := angle+(i-n*0.5)*span
			var skew := rng.randf_range(-0.35,0.34)*k
			var depth := rng.randf_range(-2.96,-1.36)
			var phase := rng.randf()*TAU
			var center_angle := a+span*0.5
			anim(10,phase,center_angle,j)
			band(center,rad+skew,2.08*k,a,span*0.92,depth,2.3, [0x463c47,0x534751,0x332e3b,0x3f3541][(i+j)%4])
			band(center,rad+skew+0.29*k,1.41*k,a+span*0.065,span*0.76,depth+0.13,0.19,0x28252f)
			anim(11,phase,center_angle,j)
			band(center,rad+skew,0.092*k,a,span*0.91,depth+0.046,0.12,RUST)
			if (i+j)%3==0:
				band(center,rad+skew+0.55*k,0.23*k,a+0.13*span,span*0.59,depth+0.18,0.06,0xae574d)
			anim()
	for i in 96:
		var a := angle+rng.randf_range(-0.78,0.78)
		var r := e+rng.randf_range(1.4,11.8)*k
		var p := Vector2.from_angle(a)*r
		var size := rng.randf_range(0.13,0.68)*k
		anim(12,rng.randf(),a,k)
		block(p.x,p.y,rng.randf_range(-1.42,-0.69),size,0.87*size,size,0xa46059 if i%7==0 else COAL)
	anim()
	if side<0:
		badge(side*(e+5.3*k),-d*(0.885 if d>8 else 0.24),k*1.34,"04 CORE",0xd68b79)
