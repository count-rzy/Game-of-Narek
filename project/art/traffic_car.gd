extends Node3D
## Original box wagon and delivery van. The collision dimensions match the body.
const Batch = preload("mesh_builder.gd")
const TYRE := Color("151920")
const TRIM := Color("bec7c4")
const DARK := Color("212930")
const GLASS := Color("29404b")
const PAINT := [Color("ebe0c0"),Color("447280"),Color("b85026"),Color("98a284")]
var distance := 0.0
var lane := 1
var touched := false
var closest := INF
var passed := false
var rewarded := false


func place(metres: float, side: int) -> void:
	distance = metres
	lane = side
	touched = false
	closest = INF
	passed = false
	rewarded = false


func build(id: int) -> void:
	var van := id%2==0
	var color: Color = PAINT[id]
	var roof := 2.06 if van else 1.51
	var w := 0.89 if van else 0.84
	var m := Batch.new()
	var lights := Batch.new()
	m.box(Vector3(0,0.37,0),Vector3(1.68,0.24,4.08),DARK)
	m.box(Vector3(0,0.72,0),Vector3(1.84,0.75,4.26),color)
	m.box(Vector3(0,roof-0.052,0.62),Vector3(2*w,0.104,2.96),color)
	m.box(Vector3(0,(roof+0.92)*0.5,0.64),Vector3(2*w-0.045,roof-1.03,2.9),GLASS)
	m.box(Vector3(0,0.41,2.16),Vector3(1.88,0.18,0.14),DARK)
	m.box(Vector3(0,0.675,2.16),Vector3(0.45,0.134,0.02),Color("ffdc9a"))
	m.box(Vector3(0,0.57,2.17),Vector3(1.42,0.032,0.022),TRIM)
	for s: float in [-1.0,1.0]:
		m.box(Vector3(s*(w-0.049),roof*0.5+0.45,2.055),Vector3(0.105,roof-0.9,0.14),color)
		m.box(Vector3(s*0.93,0.57,0),Vector3(0.04,0.092,4.21),DARK)
		m.box(Vector3(s*1.02,1.16,-0.77),Vector3(0.2,0.14,0.11),DARK)
		m.box(Vector3(s*0.95,1.1,-0.77),Vector3(0.14,0.04,0.06),DARK)
		for z in [-1.38,1.4]:
			m.cylinder(Vector3(s*0.861,0.336,z),Vector3.RIGHT*s,0.226,0.335,0.335,TYRE,16)
			m.cylinder(Vector3(s*0.98,0.336,z),Vector3.RIGHT*s,0.014,0.198,0.198,TRIM,10)
			m.cylinder(Vector3(s*0.99,0.336,z),Vector3.RIGHT*s,0.017,0.096,0.096,DARK,10)
		var lamp := Vector3(s*0.773,0.82,2.16)
		lights.box(lamp,Vector3(0.18,0.33,0.055),Color("f42118"))
		m.box(lamp+Vector3.BACK*0.033,Vector3(0.18,0.06,0.012),TRIM)
		m.box(lamp+Vector3.UP*0.142+Vector3.BACK*0.034,Vector3(0.18,0.045,0.015),Color("ff9a36"))
		if van:
			m.box(Vector3(s*w,1.49,0.99),Vector3(0.04,1.0,2.15),color)
			m.box(Vector3(s*(w+0.028),1.19,0.99),Vector3(0.018,0.14,2.15),Color("274956"))
			m.box(Vector3(s*0.388,1.49,2.117),Vector3(0.746,1.035,0.06),color)
			m.box(Vector3(s*0.395,1.626,2.158),Vector3(0.596,0.464,0.032),GLASS)
			m.box(Vector3(s*0.385,1.143,2.164),Vector3(0.746,0.152,0.023),Color("274956"))
			m.box(Vector3(s*0.126,0.94,2.158),Vector3(0.15,0.061,0.026),DARK)
			lights.box(Vector3(s*0.763,1.99,2.146),Vector3(0.12,0.036,0.016),Color("ff3012"))
		else:
			for z in [0.17,1.15]:
				m.box(Vector3(s*w,1.245,z),Vector3(0.048,0.435,0.087),DARK)
			m.box(Vector3(s*0.64,roof+0.047,0.65),Vector3(0.039,0.075,2.54),DARK)
	m.bake(self,"Body",Batch.paint(0.48,0.16))
	var lens := Batch.paint(0.23)
	lens.emission_enabled = true
	lens.emission = Color("d72c0e")
	lens.emission_energy_multiplier = 0.7
	lights.bake(self,"Lamps",lens)
