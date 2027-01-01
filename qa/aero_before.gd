extends RefCounted
## Exact v0.8.0 kit for isolated rendered A/B; never exported in the game APK.
const Batch = preload("res://art/mesh_builder.gd")
const DARK := Color("181b20")
const METAL := Color("969eac")

static func kit(kind: int) -> ArrayMesh:
	var m := Batch.new()
	var track := kind==2
	var height := 1.275 if track else 1.073
	var length := 1.94 if track else 1.78
	var z := 2.04 if track else 1.972
	m.box(Vector3(0,height,z),Vector3(length,0.046,0.221),DARK)
	m.box(Vector3(0,height+0.028,z+0.11),Vector3(length,0.037,0.028),Color("454c56"))
	m.box(Vector3(0,0.191,-2.271),Vector3(1.886,0.054,0.247),DARK)
	for s: float in [-1,1]:
		m.beam(Vector3(s*0.54,0.94,1.882),Vector3(s*0.57,height,z),0.063,0.104,DARK)
		m.box(Vector3(s*0.539,0.963,1.89),Vector3(0.114,0.036,0.149),METAL)
		m.box(Vector3(s*0.928,0.179,0),Vector3(0.168,0.118,1.91),DARK)
		m.box(Vector3(s*1.009,0.165,0),Vector3(0.018,0.028,1.89),METAL)
		if track:
			m.box(Vector3(s*length*0.5,height,z),Vector3(0.028,0.177,0.34),DARK)
			m.box(Vector3(s*length*0.5,height+0.091,z),Vector3(0.034,0.014,0.338),METAL)
			m.box(Vector3(s*0.92,0.215,-2.268),Vector3(0.04,0.102,0.314),DARK)
	if track:
		m.box(Vector3(0,0.208,2.109),Vector3(0.862,0.064,0.384),DARK)
		for j in range(-2,3):
			m.box(Vector3(j*0.19,0.188,2.139),Vector3(0.034,0.156,0.352),Color("383f48"))
	return m.to_mesh()
