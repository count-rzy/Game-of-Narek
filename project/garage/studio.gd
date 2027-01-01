extends Node3D
## The workshop has its own lighting and camera. The coupe itself is shared.
const Batch = preload("../art/mesh_builder.gd")
const STEEL := Color("343e47")
const BLACK := Color("1a2027")
const GOLD := Color("ee9e35")
const RED := Color("a5382a")
const CHROME := Color("abb8bf")
var camera := Camera3D.new()
var angle := -0.94
var zoom := false
var lift := 0.0
var size := Vector2(1280,720)
var centre_x := 425.0
var half_bay := 425.0


func _ready() -> void:
	add_child(camera)
	camera.near = 0.15
	camera.far = 26
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("141c26")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("b7c6d3")
	camera.environment.ambient_light_energy = 0.52
	camera.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_room()
	_light(Vector3(-3.0,3.3,2.3),Color("ffdaab"),4.7,8.8,true)
	_light(Vector3(3.4,2.9,2.7),Color("c4ebff"),4.0,9.0,false)
	_light(Vector3(0,3.4,-3.3),Color("b6e2ff"),5.6,8.3,false)


func frame(view: Vector2, focus: float, available: float) -> void:
	size = view
	centre_x = focus
	half_bay = available
	_compose()


func _compose() -> void:
	var factor := clampf(half_bay/433.0,0.56,1.09)
	var dist := 7.46/factor if not zoom else 5.68/factor
	var target := Vector3(0,0.79,0)
	camera.position = Vector3(0,1.97+lift,dist)
	camera.look_at(target)
	var half_fov := deg_to_rad(19.75 if not zoom else 19.0)
	camera.fov = rad_to_deg(atan(tan(half_fov)*size.y/720.0))*2.0
	var scale := camera.position.distance_to(target)*tan(deg_to_rad(camera.fov*0.5))*2.0
	camera.h_offset = (0.5*size.x-centre_x)*scale/size.y


func _light(p: Vector3, c: Color, energy: float, radius: float, shadows: bool) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = c
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 0.86
	light.shadow_enabled = shadows
	light.shadow_bias = 0.055
	add_child(light)


func _sign(text: String, p: Vector3, pixels: int, c: Color, scale_m := 0.005) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = p
	label.font_size = pixels
	label.pixel_size = scale_m
	label.outline_size = 0
	label.modulate = c
	add_child(label)


func _room() -> void:
	var m := Batch.new()
	var lamps := Batch.new()
	var ground := MeshInstance3D.new()
	var slab := PlaneMesh.new()
	slab.size = Vector2(26,25)
	ground.mesh = slab
	var surface := ShaderMaterial.new()
	surface.shader = preload("floor.gdshader")
	surface.set_shader_parameter("concrete",preload("../art/terrain/asphalt_02_diff_1k.jpg"))
	ground.material_override = surface
	add_child(ground)
	# Corrugated wall, exposed frame, and a recessed roll-up door.
	m.box(Vector3(0,3,-5.32),Vector3(25,6,0.21),BLACK)
	for i in range(-32,33):
		m.box(Vector3(0.25*i,2.5,-5.18),Vector3(0.036,5,0.08),STEEL)
	m.box(Vector3(0,0.75,-5.09),Vector3(22,1.5,0.14),Color("43505b"))
	m.box(Vector3(0,1.51,-5.002),Vector3(22,0.068,0.024),GOLD)
	for j in range(17):
		m.box(Vector3(0,0.114+j*0.22,-4.986),Vector3(5.27,0.205,0.131),Color("303d48"))
	for s: float in [-1,1]:
		for x in [2.71,5.84,8.5]:
			m.box(Vector3(x*s,2.24,-4.92),Vector3(0.178,4.48,0.207),BLACK)
			m.box(Vector3(x*s,0.642,-4.76),Vector3(0.224,1.28,0.164),GOLD)
			for j in 4:
				m.box(Vector3(x*s,0.198+j*0.284,-4.665),Vector3(0.23,0.11,0.041),BLACK)
		lamps.box(Vector3(s*2.715,2.4,-4.785),Vector3(0.046,1.96,0.058),Color("e2f7ff"))
		for i in range(6):
			var x := s*(3.12+i*0.443)
			m.box(Vector3(x,3.162,-5.067),Vector3(0.418,0.83,0.046),Color("415867"))
			lamps.box(Vector3(x,3.17,-5.038),Vector3(0.385,0.766,0.014),Color("416779"))
		m.box(Vector3(s*3.65,0.008,0.24),Vector3(0.045,0.012,8),GOLD)
		for j in 15:
			m.box(Vector3(s*3.46,0.008,-3.7+j*0.545),Vector3(0.233,0.01,0.11),GOLD,Basis(Vector3.UP,s*0.63))
	for i in 3:
		m.box(Vector3(0,3.875,-4.4+i*2.9),Vector3(22,0.21,0.22),BLACK)
		lamps.box(Vector3(0,3.749,-4.4+i*2.9),Vector3(5,0.04,0.105),Color("ccedff"))
	var sign_y := 1.88
	m.box(Vector3(0,sign_y,-4.88),Vector3(3.07,0.766,0.089),BLACK)
	_sign("N  A  R  E  K",Vector3(0,sign_y+0.063,-4.81),76,Color("ecf3ed"))
	_sign("M   O   T   O   R      W   O   R   K   S",Vector3(0,sign_y-0.243,-4.799),21,GOLD)
	for s: float in [-1,1]:
		for j in 3:
			m.box(Vector3(s*(1.175+0.093*j),sign_y+0.042,-4.80),Vector3(0.058,0.313,0.04),GOLD,Basis(Vector3.BACK,-0.35))
	_workbench(m,lamps)
	_storage(m)
	m.bake(self,"Bay",Batch.paint(0.61,0.17))
	var emissive := Batch.paint()
	emissive.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamps.bake(self,"Tube lights",emissive,false)


func _workbench(m: RefCounted, lamps: RefCounted) -> void:
	var p := Vector3(-4.204,0,-4.34)
	m.box(p+Vector3(0,0.456,0),Vector3(2.56,0.895,0.815),BLACK)
	m.box(p+Vector3(0,0.98,0),Vector3(2.689,0.101,0.879),Color("bc8654"))
	m.box(p+Vector3(0,1.621,-0.358),Vector3(2.55,1.19,0.081),STEEL)
	for i in 2:
		for j in 5:
			var front := p+Vector3(-0.626+1.24*i,0.184+0.159*j,0.425)
			m.box(front,Vector3(1.18,0.14,0.062),RED)
			m.box(front+Vector3(0,0.038,0.043),Vector3(1.096,0.026,0.043),CHROME)
	for i in 8:
		var hook := p+Vector3(-0.182+0.155*i,1.918,-0.282)
		m.cylinder(hook,Vector3.BACK,0.043,0.049,0.049,CHROME,8)
		m.beam(hook,hook+Vector3.DOWN*(0.229+i*0.033),0.045,0.036,CHROME)
	for i in 4:
		var oil := p+Vector3(-1.09+i*0.182,1.19,0)
		m.box(oil,Vector3(0.142,0.315,0.18),RED if i==1 else GOLD)
		m.box(oil+Vector3.UP*0.168,Vector3(0.077,0.05,0.088),BLACK)
		m.box(oil+Vector3.BACK*0.093,Vector3(0.13,0.117,0.017),CHROME)
	lamps.box(p+Vector3(0,2.198,-0.203),Vector3(2.504,0.051,0.085),Color("ffdfa1"))


func _storage(m: RefCounted) -> void:
	for x in [3.08,5.443]:
		m.box(Vector3(x,1.154,-4.223),Vector3(0.097,2.31,0.68),STEEL)
	for j in 2:
		var y := 0.18+j*1.062
		m.box(Vector3(4.27,y,-4.225),Vector3(2.451,0.09,0.849),GOLD)
		for i in 7:
			var p := Vector3(3.324+i*0.309,y+0.445,-4.224)
			m.cylinder(p,Vector3.RIGHT,0.265,0.392,0.392,Color("171b20"),24)
			for dx in [-0.062,0.062]:
				m.cylinder(p+Vector3.RIGHT*dx,Vector3.RIGHT,0.016,0.395,0.395,Color("272b30"),24,false)
	_sign("04",Vector3(6.71,2.221,-4.774),138,GOLD,0.007)
