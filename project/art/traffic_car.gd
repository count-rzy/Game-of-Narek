extends Node3D
## Shared chassis with two distinct upper bodies.
const Coach = preload("coachwork.gd")
const CHROME := Coach.CHROME
const Batch = preload("mesh_builder.gd")
const TYRE := Color("151920")
const TRIM := Color("bec7c4")
const DARK := Color("212930")
const GLASS := Color("29404b")
const PAINT := [Color("ebe0c0"),Color("447280"),Color("b85026"),Color("98a284")]
var distance := 0.0
var lane := 1
# Traffic uses the real longitudinal speed for collision severity.
var speed := 15.0
var cruise_speed := 15.0
var is_delivery := false
var touched := false
var closest := INF
var passed := false
var rewarded := false
var rolling: Array[MeshInstance3D] = []
var panes := ShaderMaterial.new()


func pose() -> void:
	var angle := -fmod(distance/0.347,TAU)
	for rim in rolling:
		rim.rotation.x = angle
	panes.set_shader_parameter("travel",fmod(distance/23.0,1.0))


func place(metres: float, side: int, cruise := 15.0) -> void:
	distance = metres
	lane = side
	speed = cruise
	cruise_speed = cruise
	touched = false
	closest = INF
	passed = false
	rewarded = false


func build(id: int) -> void:
	var van := id%2==0
	is_delivery = van
	var c: Color = PAINT[id]
	var body := Batch.new()
	var m := Batch.new()
	var glass := Batch.new()
	var lights := Batch.new()
	var rim_mat := Batch.paint(0.62,0.15)
	var axles := [-1.42,1.364] if van else [-1.33,1.318]
	Coach.lower_shell(body,m,[
		Vector3(0.79,0.794,-2.175),Vector3(0.858,0.864,-2.082),Vector3(0.891,0.933,-1.651),
		Vector3(0.901,1.013 if van else 0.979,-1.246),Vector3(0.908,1.012,-0.53),
		Vector3(0.912,1.026,0.2),Vector3(0.928,1.049,1.32),
		Vector3(0.912,1.041,1.94),Vector3(0.86,0.99,2.146)
	],axles,c,false)
	for s: float in [-1,1]:
		for z: float in axles:
			var centre := Vector3(s*0.83,0.348,z)
			var tyre := Batch.new()
			Coach.wheel(tyre,s,false)
			var rim := tyre.bake(self,"Rolling",rim_mat)
			rim.position = centre
			rolling.append(rim)
		m.box(Vector3(s*0.9,0.25,0),Vector3(0.076,0.069,1.73),DARK)
		m.beam(Vector3(s*0.858,1.03,-0.81),Vector3(s*1.024,1.112,-0.81),0.049,0.062,DARK)
		Coach.panel(m,Vector3(s*1.02,1.16,-0.85),Vector2(0.186,0.168),0.04,0.098,DARK)
		Coach.panel(m,Vector3(s*1.02,1.16,-0.746),Vector2(0.153,0.125),0.04,0.003,GLASS)
		if van:
			m.box(Vector3(s*0.921,0.826,0.034),Vector3(0.036,0.048,0.174),DARK)
		m.box(Vector3(s*0.936,0.552,0),Vector3(0.062,0.045,1.78),DARK)
		Coach.panel(m,Vector3(s*0.639,0.658,-2.178),Vector2(0.321,0.164),0.033,-0.021,Color("ead9b9"))
	Coach.panel(body,Vector3(0,0.562,-2.114),Vector2(1.636,0.489),0.091,-0.068,c)
	Coach.panel(m,Vector3(0,0.625,-2.19),Vector2(0.914,0.22),0.039,-0.017,DARK)
	for j in range(-2,3):
		m.box(Vector3(0,0.627+j*0.036,-2.215),Vector3(0.879,0.01,0.014),TRIM)
	Coach.panel(m,Vector3(0,0.396,-2.113),Vector2(1.762,0.17),0.06,-0.106,DARK)
	Coach.panel(body,Vector3(0,0.695,2.09),Vector2(1.765,0.613),0.065,0.058,c)
	Coach.panel(m,Vector3(0,0.375,2.11),Vector2(1.855,0.169),0.047,0.122,DARK)
	Coach.panel(m,Vector3(0,0.462,2.16),Vector2(1.75,0.027),0.012,0.058,CHROME)
	for s: float in [-1,1]:
		Coach.panel(m,Vector3(s*0.738,0.371,2.239),Vector2(0.191,0.046),0.015,0.008,Color("ba2b13"))
		m.box(Vector3(0.817*s,0.214,1.805),Vector3(0.241,0.173,0.061),DARK)
		m.beam(Vector3(s*0.877,0.371,2.166),Vector3(s*0.922,0.39,1.94),0.093,0.153,DARK)
	m.cylinder(Vector3(-0.621,0.234,2.04),Vector3.BACK,0.345,0.058,0.065,CHROME,16)
	m.cylinder(Vector3(-0.621,0.234,2.216),Vector3.BACK,0.018,0.051,0.051,TYRE,16)
	if van:
		_delivery(body,m,glass,lights,c)
	else:
		_estate(body,m,glass,lights,c)
	Coach.plate(self,m,Vector3(0,0.608 if van else 0.721,2.18),["VX 204","AM 305","XL 617","AV 812"][id])
	body.bake(self,"Enamel",Batch.paint(0.30,0.22))
	m.bake(self,"Trim",Batch.paint(0.45,0.26))
	panes.shader = preload("glass.gdshader")
	panes.set_shader_parameter("roof_height",2.02 if van else 1.59)
	panes.set_shader_parameter("pines",preload("terrain/conifers.png"))
	glass.bake(self,"Windows",panes)
	var lens := Batch.paint(0.19)
	lens.emission_enabled = true
	lens.emission = Color("e2290c")
	lens.emission_energy_multiplier = 0.47
	lights.bake(self,"Lamps",lens)
	var shade := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.72,5.6)
	shade.mesh = plane
	shade.position.y = 0.016
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow := ShaderMaterial.new()
	shadow.shader = preload("contact.gdshader")
	shade.material_override = shadow
	add_child(shade)


func _delivery(body: RefCounted, m: RefCounted, glass: RefCounted, lights: RefCounted, c: Color) -> void:
	Coach.cabin(body,m,glass,[
		[-1.595,0.876,0.785,0.858,0.879,true,true],
		[-0.917,1.806,0.789,0.871,0.98,true,false],
		[-0.827,1.901,0.803,0.871,0.98,true,true],
		[-0.61,1.958,0.817,0.881,0.981,false,true],
		[0.145,1.983,0.815,0.885,0.98,false,true],
		[0.264,2.081,0.831,0.897,0.986,true,true],
		[0.47,2.102,0.844,0.896,0.984,true,true],
		[1.98,2.102,0.844,0.896,0.984,true,true],
		[2.129,2.032,0.815,0.858,0.973,true,true]
	],c,true)
	Coach.panel(body,Vector3(0,1.462,2.04),Vector2(1.711,1.273),0.096,0.107,c)
	var accent := Color("253d48")
	for s: float in [-1,1]:
		var q := s*0.364
		Coach.panel(m,Vector3(q,1.374,2.147),Vector2(0.72,1.388),0.045,0.008,DARK)
		Coach.panel(body,Vector3(q,1.374,2.156),Vector2(0.688,1.352),0.039,0.009,c)
		Coach.panel(m,Vector3(q,1.615,2.166),Vector2(0.609,0.589),0.049,0.007,DARK)
		Coach.panel(glass,Vector3(q,1.615,2.175),Vector2(0.56,0.536),0.041,0.004,GLASS)
		for h in [0.832,1.875]:
			m.box(Vector3(s*0.733,h,2.176),Vector3(0.108,0.056,0.034),CHROME)
		m.box(Vector3(q,1.174,2.17),Vector3(0.685,0.154,0.018),accent)
		m.box(Vector3(q,1.056,2.171),Vector3(0.685,0.033,0.018),Color("ef8922"))
		m.box(Vector3(s*0.102,0.895,2.179),Vector3(0.133,0.072,0.047),DARK)
		Coach.panel(m,Vector3(s*0.802,0.768,2.16),Vector2(0.148,0.554),0.039,0.04,DARK)
		for j in 4:
			var col := [Color("b52c21"),TRIM,Color("df3125"),Color("ffa316")][j] as Color
			var part: RefCounted = lights if j%2==0 else m
			Coach.panel(part,Vector3(s*0.802,0.576+0.124*j,2.201),Vector2(0.122,0.11),0.022,0.016,col)
		m.beam(Vector3(s*0.898,0.98,0.18),Vector3(s*0.825,1.954,0.18),0.043,0.043,DARK)
		Coach.panel(body,Vector3(s*0.882,1.553,1.155),Vector2(1.52,0.615),0.069,0.015,c,s)
		m.box(Vector3(s*0.898,1.158,1.109),Vector3(0.026,0.144,1.744),accent)
		m.box(Vector3(s*0.899,1.059,1.109),Vector3(0.026,0.035,1.744),Color("ef8922"))
		m.box(Vector3(s*0.673,2.178,1.139),Vector3(0.052,0.073,1.802),DARK)
		lights.box(Vector3(s*0.71,2.034,2.159),Vector3(0.078,0.047,0.038),Color("fb5624"))
	for z in [0.363,1.09,1.935]:
		m.box(Vector3(0,2.226,z),Vector3(1.634,0.053,0.069),CHROME)
	lights.box(Vector3(0,2.045,2.18),Vector3(0.351,0.031,0.031),Color("d72a14"))



func _estate(body: RefCounted, m: RefCounted, glass: RefCounted, lights: RefCounted, c: Color) -> void:
	Coach.cabin(body,m,glass,[
		[-1.19,0.912,0.774,0.841,0.912,true,true],
		[-0.528,1.432,0.71,0.814,0.96,true,false],
		[-0.39,1.494,0.725,0.82,0.959,false,true],
		[0.126,1.527,0.722,0.82,0.971,false,true],
		[0.995,1.538,0.73,0.839,0.994,false,true],
		[1.622,1.513,0.735,0.84,0.991,false,true],
		[1.812,1.486,0.733,0.84,0.995,true,true],
		[2.104,0.972,0.78,0.853,0.964,true,false]
	],c,false)
	for s: float in [-1,1]:
		for z: float in [0.18,0.994,1.727]:
			m.beam(Vector3(0.743*s,1.51,z),Vector3(0.849*s,1.016,z+0.071),0.045,0.064,DARK)
		for z: float in [0.255,1.103]:
			m.beam(Vector3(0.934*s,0.97,z),Vector3(0.921*s,0.59,z),0.011,0.011,DARK)
			m.box(Vector3(0.935*s,0.846,z-0.17),Vector3(0.056,0.04,0.146),DARK)
		m.beam(Vector3(0.621*s,1.625,-0.212),Vector3(0.621*s,1.64,1.627),0.039,0.047,CHROME)
		for z: float in [-0.21,0.791,1.617]:
			m.box(Vector3(s*0.618,1.6,z),Vector3(0.054,0.09,0.102),DARK)
		Coach.panel(m,Vector3(0.603*s,0.84,2.14),Vector2(0.512,0.214),0.045,0.043,DARK)
		Coach.panel(lights,Vector3(0.61*s,0.869,2.186),Vector2(0.46,0.103),0.027,0.012,Color("ae0e12"))
		m.box(Vector3(0.609*s,0.787,2.196),Vector3(0.438,0.036,0.02),TRIM)
		m.box(Vector3(s*0.802,0.787,2.209),Vector3(0.082,0.036,0.013),Color("f49822"))
		m.box(Vector3(s*0.534,0.63,2.158),Vector3(0.134,0.045,0.009),TRIM)
		m.beam(Vector3(s*0.729,1.534,1.803),Vector3(s*0.83,1.039,2.091),0.043,0.039,DARK)
	for j in 7:
		var t := (j+1)/8.0
		var p := Vector3(0,1.561,1.837).lerp(Vector3(0,1.042,2.14),t)
		m.box(p,Vector3(1.291,0.004,0.007),Color("383133"))
	m.beam(Vector3(0,1.048,2.174),Vector3(0.566,1.13,2.113),0.027,0.026,DARK)
	m.box(Vector3(0,1.552,1.818),Vector3(1.513,0.045,0.135),c)
	lights.box(Vector3(0,1.546,1.889),Vector3(0.494,0.026,0.017),Color("c6230e"))
	Coach.panel(m,Vector3(0,0.857,2.169),Vector2(0.107,0.066),0.032,0.021,CHROME)
