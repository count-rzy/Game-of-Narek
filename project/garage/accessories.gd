extends RefCounted
const Batch = preload("../art/mesh_builder.gd")
const Coach = preload("../art/coachwork.gd")
const DARK := Color("181b20")
const METAL := Color("969eac")


static func rim(kind: int, s: float) -> ArrayMesh:
	var m := Batch.new()
	Coach.wheel(m,s,true,false)
	var axis := Vector3.RIGHT*s
	var spokes := 6 if kind==1 else 10
	var alloy := Color("df974e") if kind==1 else Color("e4eff6")
	var r := 0.209 if kind==1 else 0.224
	var hub := axis*0.159
	m.cylinder(axis*0.138,axis,0.012,r,r,DARK,36)
	Coach.ring(m,hub,axis,r-0.017,r,0.008,alloy,44)
	Coach.ring(m,hub,axis,r,r+0.009,-0.022,METAL,44)
	Coach.ring(m,axis*0.146,axis,0.08,r-0.034,0.001,Color("45474e"),40)
	m.box(axis*0.149+Vector3.BACK*0.121,Vector3(0.012,0.13,0.058),Color("db321b"))
	for i in spokes:
		var ray := Vector3.UP.rotated(axis,i*TAU/spokes)
		var normal := axis.cross(ray)
		var root := hub+ray*0.041
		var outer := hub+ray.rotated(axis,0.085)*(r-0.006)
		if kind==1:
			m.face(root-normal*0.018,root+normal*0.018,outer+normal*0.024,outer-normal*0.024,alloy)
			m.beam(root,outer,0.012,0.015,alloy)
		else:
			m.beam(root,outer+normal*0.023,0.011,0.017,alloy)
			m.beam(root,outer-normal*0.018,0.011,0.013,METAL)
	m.cylinder(hub,axis,0.02,0.061,0.051,alloy,24)
	m.cylinder(hub+axis*0.014,axis,0.01,0.033,0.033,DARK,24)
	for j in 5:
		var v := Vector3.UP.rotated(axis,TAU*j/5.0)
		m.cylinder(hub+axis*0.013+v*0.044,axis,0.013,0.008,0.008,Coach.EDGE,6)
	m.smooth_normals(0.88)
	return m.to_mesh()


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
