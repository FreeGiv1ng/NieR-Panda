extends RefCounted

# Isolated R4 shell. The six rosters deliberately exercise different
# behaviours without installing any of the nine production encounters.
const TITLES := ["基础火力", "旋转与停发", "追击与绕侧", "有限复制", "保护核心", "混合战斗"]
const HINTS := [
	"左侧单点发射 Y，中央扇形发射 N，右侧环形交替发射 Y/N。",
	"观察四臂旋转和停发窗口。旧弹会沿原方向继续飞行。",
	"侧移越过白锥，命中黑体。贴身有伤害，可以穿行或闪避。",
	"观察地面预告，击破复制源和已出生子代。重开可尝试抢杀源。",
	"先观察受护目标，再击破中央靠后的黑核，清除两侧火力。",
	"在交错火力和追击下找出保护核心与复制源，清除所有必要目标。"
]

static func actor(key: String, kind: String, x: float, z: float, overrides := {}) -> Dictionary:
	return {"key":key,"kind":kind,"point":Vector3(x,0,z),"required":true,"overrides":overrides}

static func roster(mode: int) -> Array:
	match mode:
		1: return [
			actor("left","N01",-5,-1,{"pattern":"Y","first":0.6}),
			actor("center","N02",0,-4,{"pattern":"N","first":1.25}),
			actor("right","N03",5,-1,{"pattern":"YNYN","first":1.85})]
		2: return [actor("rotor","N03-R",0,-1,{"pattern":"combined"})]
		3: return [actor("pursuer","N04",4,0),actor("shield","N04-S",-2,1)]
		4: return [actor("source","S-V01",0,-2)]
		5: return [actor("core","S-V02",0,-3),
			actor("left","N01",-4,1,{"first":1.4}),
			actor("right","N02",5,0,{"first":2.1,"pattern":"YYNN"})]
		6: return [actor("core","S-V02",-5,-4,{"hp":4}),actor("source","S-V01",4,-4,{"hp":5}),
			actor("rotor","N03-R",0,-1,{"hp":8,"pattern":"YNYN","first":0.6}),
			actor("sniper","N01",6,2,{"hp":4,"pattern":"round","first":1.2}),
			actor("pursuer","N04",-5,1,{"hp":5})]
	return []

static func protections(mode: int) -> Dictionary:
	match mode:
		5: return {"left":"core","right":"core"}
		6: return {"source":"core"}
	return {}

static func sources(mode: int) -> Dictionary:
	if mode not in [4,6]:
		return {}
	var points := [Vector3(-3,0,0),Vector3(3,0,0)] if mode==4 else [Vector3(6,0,-1),Vector3(3,0,1)]
	return {"source":{"points":points,"first":1.8,"interval":3.0,"warning":0.9,
		"child_kind":"N04","total":2,"live":2,"required":true}}
