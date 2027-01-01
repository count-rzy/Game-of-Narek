extends Node3D
## Original fastback coupe. Local -Z is forward. Units are metres.
const MeshBatch = preload("mesh_builder.gd")
const Coach = preload("coachwork.gd")
const Fastback = preload("fastback.gd")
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
	Fastback.bodywork(body,detail,ENAMEL)
	Fastback.canopy(body,detail,windows,ENAMEL)
	Fastback.interior(detail)
	for side: float in [-1,1]:
		for z: float in axle:
			_make_wheel(Vector3(side*0.861,0.348,z),side)
	_tail(body,detail,lights)
	_nose(body,detail)
	# A shallow curved fascia wraps around the quarter panels instead of ending in a flat plate.
	for part in [body,detail,lights]:
		_curve_fascia(part)
	# More convincing rolled body surfaces, with hard panel and bumper edges.
	body.smooth_normals(0.63)
	windows.smooth_normals(0.55)
	glass.shader = preload("glass.gdshader")
	glass.set_shader_parameter("pines",preload("terrain/conifers.png"))
	rust.shader = preload("rust.gdshader")
	rust.set_shader_parameter("forest",preload("terrain/conifers.png"))
	rust.set_shader_parameter("corrosion",preload("terrain/car_corrosion.png"))
	chrome.shader = preload("trim.gdshader")
	brake.shader = chrome.shader
	brake.set_shader_parameter("lamps",true)
	brake.set_shader_parameter("rectangular_lenses",true)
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


func _curve_fascia(m: RefCounted) -> void:
	for i in m.verts.size():
		var p: Vector3=m.verts[i]
		# The central plate and emblems remain stationary; sweep begins at the lamps.
		var blend := smoothstep(1.82,2.24,absf(p.z))
		var edge := smoothstep(0.24,0.91,absf(p.x))
		var offset := 0.056*edge*edge*blend
		p.z-=signf(p.z)*offset
		m.verts[i]=p
		var n: Vector3=m.normals[i]
		n.x+=signf(p.x)*edge*blend*absf(n.z)*0.15
		m.normals[i]=n.normalized()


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
		# New recessed three-cell lenses: smoked surround, prism glass and separate amber end.
		var lamp := Vector3(s*0.571,0.712,2.218)
		Coach.panel(m,lamp,Vector2(0.508,0.222),0.043,0.025,CHROME)
		Coach.panel(m,lamp+Vector3.BACK*0.026,Vector2(0.477,0.198),0.034,0.012,BLACK)
		Coach.panel(lights,lamp+Vector3.BACK*0.040,Vector2(0.441,0.163),0.022,0.011,Color("871512"))
		Coach.panel(lights,Vector3(s*0.745,0.712,2.270),Vector2(0.089,0.159),0.018,0.005,Color("d97a22"))
		for j in 13:
			var x := s*(0.365+j*0.033)
			lights.beam(Vector3(x,0.650,2.273),Vector3(x,0.774,2.273),0.004,0.003,Color("b63525"))
		for j in 3:
			m.box(Vector3(s*(0.47+j*0.12),0.712,2.274),Vector3(0.009,0.16,0.009),Color("392026"))
		Coach.panel(m,Vector3(0.674*s,0.448,2.286),Vector2(0.148,0.042),0.016,0.009,Color("8e1613"))
		Coach.panel(m,Vector3(0.377*s,0.46,2.285),Vector2(0.073,0.16),0.02,0.02,RUBBER)
		m.beam(Vector3(s*0.885,0.455,2.199),Vector3(s*0.929,0.475,1.951),0.091,0.125,CHROME)
		m.beam(Vector3(s*0.911,0.447,2.21),Vector3(s*0.966,0.47,1.95),0.045,0.061,RUBBER)
		# Subtle pressed tail lip, above the recessed prismatic-lens fascia.
		for j in 12:
			var x0 := s*j/12.0*0.84
			var x1 := s*(j+1)/12.0*0.84
			body.beam(Vector3(x0,0.925-0.035*absf(x0),2.15),Vector3(x1,0.925-0.035*absf(x1),2.15),0.035,0.027,ENAMEL)
		m.box(Vector3(s*0.474,0.24,1.657),Vector3(0.271,0.147,0.58),Color("3f3935"))
		for i in 2:
			var p := Vector3(s*(0.543+0.127*i),0.271,2.081)
			m.cylinder(p,Vector3.BACK,0.35,0.058,0.061,CHROME,24)
			m.cylinder(p+Vector3.BACK*0.178,Vector3.BACK,0.009,0.051,0.051,Color("070709"),24)
			Coach.ring(m,p+Vector3.BACK*0.184,Vector3.BACK,0.052,0.061,0.003,EDGE)
	m.beam(Vector3(-0.817,0.971,1.93),Vector3(-0.834,1.364,2.03),0.006,0.006,BLACK)


func _nose(body: RefCounted, m: RefCounted) -> void:
	Coach.panel(body,Vector3(0,0.544,-2.216),Vector2(1.711,0.483),0.075,-0.069,ENAMEL)
	Coach.panel(m,Vector3(0,0.616,-2.285),Vector2(1.657,0.26),0.052,-0.019,BLACK)
	for i in range(-3,4):
		m.box(Vector3(0,0.615+i*0.027,-2.31),Vector3(0.958,0.011,0.015),HUB)
	Coach.panel(m,Vector3(0,0.374,-2.24),Vector2(1.783,0.115),0.052,-0.091,CHROME)
	Coach.panel(m,Vector3(0,0.365,-2.337),Vector2(1.728,0.039),0.017,-0.015,BLACK)
	Coach.panel(m,Vector3(0,0.249,-2.197),Vector2(1.632,0.102),0.031,-0.082,RUBBER)
	for s: float in [-1,1]:
		Coach.panel(m,Vector3(s*0.661,0.634,-2.298),Vector2(0.34,0.31),0.126,-0.021,TRIM)
		Coach.lamps(m,m,Vector3(s*0.661,0.634,-2.326),Vector3.FORWARD,0.127,false)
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
