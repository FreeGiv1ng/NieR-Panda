extends Node3D

const Fragments := preload("res://assets/effects/p2_d/fragments.gd")
var chips := Fragments.new()


func setup(point: Vector3, radius: float, seed_value: int) -> void:
	position = point
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#242425")
	var mesh := BoxMesh.new()
	mesh.size = Vector3(radius*0.55,0.02,0.08)
	mesh.material = material
	for x: int in [-1,1]:
		for z: int in [-1,1]:
			for horizontal: bool in [true,false]:
				var bar := MeshInstance3D.new()
				bar.mesh = mesh
				var inset := mesh.size.x*0.5-0.04
				bar.position = Vector3(x*(radius-(inset if horizontal else 0.0)),0.035,z*(radius-(0.0 if horizontal else inset)))
				bar.rotation.y = 0.0 if horizontal else PI*0.5
				add_child(bar)
	add_child(chips)
	chips.configure(&"reconstruct",18,Color("#29292c"),Color("#a6a7ac"),0.12,radius*1.4,seed_value)
	sample(0.0)


func sample(progress: float) -> void:
	var center := global_position + Vector3.UP*0.42
	chips.sample(clampf(progress,0.0,0.96),center,center)
