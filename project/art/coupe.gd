extends Node3D
## Original fastback coupe. Local -Z is forward. Units are metres.
const MeshBatch = preload("mesh_builder.gd")
const Coach = preload("coachwork.gd")
const Parts = preload("../garage/accessories.gd")
const Catalog = preload("../garage/catalog.gd")
const RUBBER := Coach.RUBBER
const CHROME := Coach.CHROME
const EDGE := Coach.EDGE
const HUB := Coach.HUB
const ENAMEL := Color("ba582c")
const TRIM := Color("bdb7a5")
const BLACK := Color("222124")
const GLASS := Color("273c49")
var shell := Node3D.new()
var wheels: Array[Node3D] = []
var brake := ShaderMaterial.new()
var chrome := ShaderMaterial.new()
var wheel_finish := ShaderMaterial.new()
var rust := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var wear := Vector2(-1,-1)
var spin := 0.0
var rims := {}
var aero := MeshInstance3D.new()
var kits := {}


func _ready() -> void:
	add_child(shell)
	shell.add_child(aero)
	aero.material_override = MeshBatch.paint(0.32,0.34)
	var body := MeshBatch.new()
	var detail := MeshBatch.new()
	var windows := MeshBatch.new()
	var lights := MeshBatch.new()
	wheel_finish.shader = preload("wheel.gdshader")
	var axle := [-1.39,1.39]
	Coach.lower_shell(body,detail,[
		Vector3(0.795,0.778,-2.28),Vector3(0.879,0.824,-2.22),
		Vector3(0.91,0.867,-2.064),Vector3(0.929,0.922,-1.58),
		Vector3(0.921,0.928,-1.36),Vector3(0.91,0.91,-1.08),
		Vector3(0.91,0.886,-0.64),Vector3(0.91,0.883,0.06),
		Vector3(0.914,0.904,0.614),Vector3(0.935,0.982,1.305),
		Vector3(0.942,0.987,1.56),Vector3(0.945,0.943,1.92),
		Vector3(0.932,0.925,2.1),Vector3(0.863,0.903,2.185)
	],axle,ENAMEL,true)
	Coach.cabin(body,detail,windows,[
		[-1.105,0.832,0.795,0.82,0.83,true,true],
		[-0.455,1.248,0.712,0.82,0.85,true,false],
		[-0.33,1.297,0.693,0.825,0.858,false,true],
		[-0.105,1.327,0.684,0.823,0.855,false,true],
		[0.24,1.331,0.682,0.825,0.854,false,true],
		[0.508,1.315,0.684,0.834,0.865,false,true],
		[0.636,1.282,0.697,0.838,0.88,false,true],
		[0.96,1.166,0.719,0.85,0.914,false,false],
		[1.59,0.925,0.751,0.858,0.93,true,false],
		[1.68,0.886,0.756,0.85,0.926,true,false]
	],ENAMEL,false)
	# Sloped quarter windows with deep C pillars and a raised roof gutter.
	for s: float in [-1.0,1.0]:
		var x := Vector3.RIGHT*s
		var low := Vector3(0.821*s,0.888,-1.038)
		var top := Vector3(0.713*s,1.263,-0.445)
		var rear := Vector3(0.837*s,0.937,1.13)
		var crown := Vector3(0.697*s,1.284,0.64)
		windows.face(low,top,crown,rear,GLASS)
		detail.beam(low,top,0.036,0.031,BLACK)
		body.beam(low+x*0.015,top+x*0.01,0.042,0.046,ENAMEL)
		detail.beam(top,crown,0.032,0.039,BLACK)
		detail.beam(low,rear,0.025,0.023,TRIM)
		detail.beam(crown,rear,0.051,0.045,BLACK)
		detail.beam(Vector3(s*0.844,0.895,0.384),Vector3(s*0.69,1.328,0.339),0.065,0.055,BLACK)
		body.face(crown,Vector3(s*0.746,0.936,1.59),Vector3(s*0.918,0.961,1.59),rear,ENAMEL)
		var door := [Vector3(0.94*s,0.793,-0.826),Vector3(0.908*s,0.696,-0.80),Vector3(0.861*s,0.313,-0.765),
			Vector3(0.874*s,0.308,0.46),Vector3(0.91*s,0.556,0.54),Vector3(0.93*s,0.791,0.552)]
		for k in range(1,door.size()):
			detail.beam(door[k-1],door[k],0.009,0.009,BLACK)
		detail.box(Vector3(s*0.91,0.219,0),Vector3(0.081,0.06,1.88),BLACK)
		detail.box(Vector3(s*0.912,0.259,0),Vector3(0.059,0.018,1.9),TRIM)
		detail.box(Vector3(s*0.917,0.716,0.354),Vector3(0.03,0.064,0.206),BLACK)
		detail.box(Vector3(s*0.938,0.731,0.354),Vector3(0.02,0.026,0.165),TRIM)
		detail.beam(Vector3(0.84*s,0.9,-0.73),Vector3(1.022*s,0.989,-0.71),0.06,0.04,BLACK)
		Coach.panel(detail,Vector3(1.062*s,1.019,-0.745),Vector2(0.21,0.123),0.044,0.107,BLACK)
		Coach.panel(detail,Vector3(1.062*s,1.019,-0.635),Vector2(0.179,0.096),0.036,0.008,Color("647683"))
		for z: float in axle:
			_make_wheel(Vector3(s*0.861,0.348,z),s)
			detail.box(Vector3(s*0.867,0.222,z+0.413),Vector3(0.221,0.228,0.023),RUBBER)
		for i in 3:
			var vent := Vector3(s*0.986,0.728,1.824+i*0.054)
			detail.beam(vent,vent+Vector3(-0.01*s,0.116,0.037),0.024,0.021,BLACK)
		# Recessed deck seams and twin hood ridges.
		detail.beam(Vector3(s*0.66,0.963,1.61),Vector3(s*0.688,0.916,2.134),0.011,0.01,BLACK)
		body.beam(Vector3(s*0.402,0.928,-1.013),Vector3(s*0.36,0.862,-2.092),0.055,0.025,ENAMEL)
	_tail(body,detail,lights)
	_nose(body,detail)
	# More convincing rolled body surfaces, with hard panel and bumper edges.
	body.smooth_normals(0.84)
	glass.shader = preload("glass.gdshader")
	glass.set_shader_parameter("pines",preload("terrain/conifers.png"))
	rust.shader = preload("rust.gdshader")
	rust.set_shader_parameter("forest",preload("terrain/conifers.png"))
	chrome.shader = preload("trim.gdshader")
	brake.shader = chrome.shader
	brake.set_shader_parameter("lamps",true)
	body.bake(shell,"Weathered steel",rust)
	detail.bake(shell,"Chrome and trim",chrome)
	windows.bake(shell,"Glass",glass)
	lights.bake(shell,"Rear lights",brake)
	var shade := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.76,5.5)
	shade.mesh = plane
	shade.position.y = 0.019
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var soft := ShaderMaterial.new()
	soft.shader = preload("contact.gdshader")
	shade.material_override = soft
	add_child(shade)


func _tail(body: RefCounted, m: RefCounted, lights: RefCounted) -> void:
	Coach.panel(body,Vector3(0,0.614,2.123),Vector2(1.773,0.594),0.119,0.06,ENAMEL)
	Coach.panel(m,Vector3(0,0.707,2.174),Vector2(1.744,0.328),0.082,0.016,TRIM)
	Coach.panel(m,Vector3(0,0.707,2.192),Vector2(1.714,0.299),0.076,0.012,Color("211f20"))
	for j in range(-4,5):
		m.box(Vector3(0,0.71+j*0.029,2.21),Vector3(1.62,0.009,0.01),Color("383334"))
	Coach.panel(m,Vector3(0,0.69,2.214),Vector2(0.586,0.204),0.048,0.013,BLACK)
	Coach.plate(shell,m,Vector3(0,0.689,2.23),"N A R E K")
	m.box(Vector3(0,0.798,2.234),Vector3(0.25,0.024,0.063),CHROME)
	# Tail panel fasteners, folded rear lip and stamped horizontal seams.
	for side: float in [-1,1]:
		for x: float in [0.31,0.81]:
			m.cylinder(Vector3(side*x,0.831,2.219),Vector3.BACK,0.011,0.008,0.008,HUB,8)
		m.beam(Vector3(side*0.15,0.934,2.06),Vector3(side*0.64,0.952,1.90),0.009,0.009,BLACK)
		m.box(Vector3(side*0.76,0.566,2.232),Vector3(0.112,0.018,0.013),TRIM)
	# Folded steel bumper, rubber strip and inset reflectors.
	Coach.panel(m,Vector3(0,0.451,2.142),Vector2(1.863,0.156),0.068,0.118,CHROME)
	Coach.panel(m,Vector3(0,0.447,2.26),Vector2(1.84,0.071),0.031,0.021,RUBBER)
	Coach.panel(m,Vector3(0,0.292,2.095),Vector2(1.66,0.145),0.067,0.079,Color("27262a"))
	for s: float in [-1,1]:
		for i in 2:
			var lamp := Vector3(s*(0.432+0.27*i),0.712,2.218)
			Coach.lamps(m,lights,lamp,Vector3.BACK,0.113 if i==0 else 0.12,true)
		Coach.panel(m,Vector3(0.674*s,0.448,2.286),Vector2(0.148,0.042),0.016,0.009,Color("8e1613"))
		Coach.panel(m,Vector3(0.377*s,0.46,2.285),Vector2(0.073,0.16),0.02,0.02,RUBBER)
		m.beam(Vector3(s*0.885,0.455,2.199),Vector3(s*0.929,0.475,1.951),0.091,0.125,CHROME)
		m.beam(Vector3(s*0.911,0.447,2.21),Vector3(s*0.966,0.47,1.95),0.045,0.061,RUBBER)
		# Low rolled deck lip.
		body.beam(Vector3(0,0.946,2.123),Vector3(s*0.86,0.94,2.098),0.117,0.066,ENAMEL)
		m.beam(Vector3(0,0.922,2.19),Vector3(s*0.87,0.916,2.16),0.03,0.018,BLACK)
		body.beam(Vector3(s*0.856,0.938,2.103),Vector3(s*0.875,0.951,1.935),0.043,0.035,ENAMEL)
		m.box(Vector3(s*0.474,0.24,1.657),Vector3(0.271,0.147,0.58),Color("3f3935"))
		for i in 2:
			var p := Vector3(s*(0.543+0.127*i),0.271,2.081)
			m.cylinder(p,Vector3.BACK,0.35,0.058,0.061,CHROME,24)
			m.cylinder(p+Vector3.BACK*0.178,Vector3.BACK,0.009,0.051,0.051,Color("070709"),24)
			Coach.ring(m,p+Vector3.BACK*0.184,Vector3.BACK,0.052,0.061,0.003,EDGE)
	m.beam(Vector3(-0.843,0.963,1.75),Vector3(-0.851,1.586,1.944),0.009,0.009,BLACK)


func _nose(body: RefCounted, m: RefCounted) -> void:
	Coach.panel(body,Vector3(0,0.544,-2.216),Vector2(1.711,0.483),0.075,-0.069,ENAMEL)
	Coach.panel(m,Vector3(0,0.616,-2.285),Vector2(1.657,0.26),0.052,-0.019,BLACK)
	for i in range(-3,4):
		m.box(Vector3(0,0.615+i*0.027,-2.31),Vector3(0.958,0.011,0.015),HUB)
	Coach.panel(m,Vector3(0,0.374,-2.24),Vector2(1.783,0.115),0.052,-0.091,CHROME)
	Coach.panel(m,Vector3(0,0.365,-2.337),Vector2(1.728,0.039),0.017,-0.015,BLACK)
	Coach.panel(m,Vector3(0,0.249,-2.197),Vector2(1.632,0.102),0.031,-0.082,RUBBER)
	for s: float in [-1,1]:
		for x: float in [0.558,0.739]:
			Coach.lamps(m,m,Vector3(s*x,0.621,-2.302),Vector3.FORWARD,0.081,false)
		m.box(Vector3(s*0.681,0.443,-2.293),Vector3(0.252,0.056,0.026),Color("f79723"))
		# Inset vents and bumper fasteners, not stick-on trim.
		for i in 5:
			m.box(Vector3(s*(0.17+i*0.046),0.532,-2.308),Vector3(0.016,0.122,0.018),HUB)
		m.cylinder(Vector3(s*0.72,0.374,-2.35),Vector3.FORWARD,0.012,0.012,0.012,EDGE,8)


func _make_wheel(centre: Vector3, s: float) -> void:
	var wheel := Node3D.new()
	add_child(wheel)
	wheels.append(wheel)
	wheel.position = centre
	var mesh := MeshBatch.new()
	Coach.wheel(mesh,s,true)
	mesh.smooth_normals(0.88)
	var rim := mesh.bake(wheel,"Wheel",wheel_finish)
	rims[Vector2i(0,int(s))] = rim.mesh


func equip(fit: Dictionary, stage: int, indoor: bool) -> void:
	var lamp: int = Catalog.value(fit,"lights")
	rust.set_shader_parameter("enamel",Catalog.value(fit,"paint"))
	rust.set_shader_parameter("finish_level",float(stage))
	rust.set_shader_parameter("indoor",indoor)
	glass.set_shader_parameter("indoor",indoor)
	for material in [chrome,brake]:
		material.set_shader_parameter("lens_type",lamp)
	var kind: int = Catalog.value(fit,"rims")
	for wheel in wheels:
		var side := signf(wheel.position.x)
		var key := Vector2i(kind,int(side))
		if not rims.has(key):
			rims[key] = Parts.rim(kind,side)
		var mesh := wheel.get_child(0) as MeshInstance3D
		mesh.mesh = rims[key]
	wheel_finish.set_shader_parameter("restored",kind!=0)
	var kit: int = Catalog.value(fit,"aero")
	if kit!=0 and not kits.has(kit):
		kits[kit] = Parts.kit(kit)
	aero.mesh = kits.get(kit,null)
	shell.position.y = (float(Catalog.value(fit,"suspension"))-1.0)*0.087


func pose(travel: float, wheel_angle: float, roll: float, pitch: float, stopping: bool) -> void:
	spin = fmod(spin-travel/0.347,TAU)
	for w in wheels:
		w.rotation = Vector3(spin, -wheel_angle if w.position.z<0 else 0.0, 0.0)
	shell.rotation.z = roll
	shell.rotation.x = pitch
	brake.set_shader_parameter("braking",1.0 if stopping else 0.0)


func damage(left: int, right: int) -> void:
	var level := Vector2(minf(1.0,sqrt(left/80.0)),minf(1.0,sqrt(right/80.0)))
	if level!=wear:
		wear = level
		for material in [chrome,brake,rust]:
			material.set_shader_parameter("wear",wear)
