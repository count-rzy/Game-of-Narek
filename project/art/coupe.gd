extends Node3D
## Original fastback coupe. Local -Z is forward. Units are metres.
const MeshBatch = preload("mesh_builder.gd")
const Coach = preload("coachwork.gd")
const Fastback = preload("fastback.gd")
const Parts = preload("../garage/accessories.gd")
const Catalog = preload("../garage/catalog.gd")
const Suspension = preload("../driving/suspension.gd")
const RUBBER := Coach.RUBBER
const CHROME := Coach.CHROME
const EDGE := Coach.EDGE
const HUB := Coach.HUB
const ENAMEL := Color("ba582c")
const TRIM := Color("bdb7a5")
const BLACK := Color("222124")
const GLASS := Color("273c49")
const VISUAL_FRONT_OFFSET := Suspension.FRONT_INSET
const VISUAL_REAR_OFFSET := Suspension.REAR_INSET
const VISUAL_WHEEL_WIDTH := 0.81
const GT_STATIC_DROP := -0.018
var shell := Node3D.new()
var wheels: Array[Node3D] = []
var brake := ShaderMaterial.new()
var chrome := ShaderMaterial.new()
var wheel_finish := ShaderMaterial.new()
var rust := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var wear := Vector2(-1,-1)
var spin := 0.0
var ride_height := 0.0
var rims := {}
var aero := MeshInstance3D.new()
var kits := {}


func _ready() -> void:
	add_child(shell)
	shell.add_child(aero)
	aero.material_override = MeshBatch.paint(0.56,0.12)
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
	body.smooth_normals(0.86)
	detail.smooth_normals(0.88)
	windows.smooth_normals(0.55)
	glass.shader = preload("glass.gdshader")
	glass.set_shader_parameter("pines",preload("terrain/pine_impostors.png"))
	glass.set_shader_parameter("premium",true)
	glass.set_shader_parameter("roof_height",1.35)
	rust.shader = preload("rust.gdshader")
	rust.set_shader_parameter("forest",preload("terrain/pine_impostors.png"))
	rust.set_shader_parameter("corrosion",preload("terrain/car_corrosion.png"))
	for material in [glass,rust]:
		material.set_shader_parameter("sky_alpine",preload("terrain/sky_alpine.jpg"))
		material.set_shader_parameter("sky_winter",preload("terrain/sky_winter.jpg"))
		material.set_shader_parameter("sky_japan",preload("terrain/sky_japan.jpg"))
	chrome.shader = preload("trim.gdshader")
	chrome.set_shader_parameter("premium_trim",true)
	brake.shader = chrome.shader
	brake.set_shader_parameter("lamps",true)
	brake.set_shader_parameter("rectangular_lenses",true)
	brake.set_shader_parameter("sculpted_lenses",true)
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
		var offset := (0.112 if p.z>0 else 0.087)*edge*edge*blend
		p.z-=signf(p.z)*offset
		m.verts[i]=p
		var n: Vector3=m.normals[i]
		n.x+=signf(p.x)*edge*blend*absf(n.z)*0.24
		m.normals[i]=n.normalized()


# A substantial wraparound painted bumper/apron, with actual bevels and
# controlled corner sweep. The recesses are separate satin-black parts.
func _bumper_apron(body: RefCounted,m: RefCounted,rear: bool) -> void:
	var rows: Array[PackedVector3Array]=[]
	var insert: Array[PackedVector3Array]=[]
	var direction:=1.0 if rear else -1.0
	var width:=0.868 if rear else 0.852
	for i in 25:
		var x:=lerpf(-width,width,i/24.0)
		var corner:=smoothstep(0.55,width,absf(x))
		var front:=(2.295 if rear else 2.354)-0.094*corner
		var back:=(2.100 if rear else 2.165)-0.064*corner
		var top:=(0.500 if rear else 0.485)+0.028*corner
		var bottom:=(0.284 if rear else 0.263)+0.048*corner
		rows.append(PackedVector3Array([
			Vector3(x,top-0.010,direction*back),
			Vector3(x,top,direction*(front-0.040)),
			Vector3(x,top-0.018,direction*(front-0.013)),
			Vector3(x,top-0.054,direction*front),
			Vector3(x,bottom+0.037,direction*(front-0.006)),
			Vector3(x,bottom+0.010,direction*(front-0.026)),
			Vector3(x,bottom,direction*(front-0.058)),
			Vector3(x,bottom+0.011,direction*(back+0.018))]))
		var y:=top-0.042
		insert.append(PackedVector3Array([
			Vector3(x,y+0.014,direction*(front-0.013)),
			Vector3(x,y+0.009,direction*(front+0.002)),
			Vector3(x,y-0.009,direction*(front+0.005)),
			Vector3(x,y-0.017,direction*(front-0.006)),
			Vector3(x,y-0.016,direction*(front-0.020))]))
	Parts._loft(body,rows,ENAMEL)
	Parts._loft(m,insert,Color("20242a"))

# Contours are in panel-space xy; bevels add depth to each optical unit.
func _lens_panel(m: RefCounted,contour: Array,side: float,z: float,scale: float,depth: float,tint: Color,ring_only:=false) -> void:
	var centre:=Vector2.ZERO
	for p: Vector2 in contour: centre+=p
	centre/=float(contour.size())
	var outer:=PackedVector3Array();var inner:=PackedVector3Array()
	for p: Vector2 in contour:
		var pos:=centre+(p-centre)*scale
		var inset:=centre+(p-centre)*scale*0.89
		outer.append(Vector3(pos.x*side,pos.y,z));inner.append(Vector3(inset.x*side,inset.y,z+depth))
	var c:=Vector3(centre.x*side,centre.y,z+depth+0.003)
	for i in outer.size():
		var j:=posmod(i+1,outer.size())
		if side>0:
			m.face(outer[j],outer[i],inner[i],inner[j],tint)
			if not ring_only: m.face(inner[j],inner[i],c,c,tint)
		else:
			m.face(outer[i],outer[j],inner[j],inner[i],tint)
			if not ring_only: m.face(inner[i],inner[j],c,c,tint)


func _tail(body: RefCounted,m: RefCounted,lights: RefCounted) -> void:
	# The broad black rear fascia is framed by the painted shoulders. Small,
	# beveled optical units sit into it rather than hovering on the surface.
	Coach.panel(m,Vector3(0,0.717,2.226),Vector2(1.565,0.232),0.035,0.008,BLACK)
	Coach.panel(m,Vector3(0,0.716,2.236),Vector2(1.524,0.210),0.029,0.006,Color("25292e"))
	Coach.plate(shell,m,Vector3(0,0.677,2.243),"N A R E K")
	m.beam(Vector3(-0.101,0.821,2.244),Vector3(0.101,0.821,2.244),0.011,0.013,Color("a9aca3"))
	_bumper_apron(body,m,true)
	var housing: Array=[Vector2(0.284,0.649),Vector2(0.294,0.785),Vector2(0.330,0.802),
		Vector2(0.701,0.802),Vector2(0.764,0.774),Vector2(0.780,0.670),Vector2(0.748,0.645)]
	for s: float in [-1,1]:
		_lens_panel(m,housing,s,2.240,1.0,0.011,BLACK)
		_lens_panel(m,housing,s,2.251,0.96,0.008,Color("717a7c"),true)
		# Two long prismatic red cells, white reverse segment and separate
		# amber outer segment. Small gaps expose real black internal dividers.
		var red_top: Array=[Vector2(0.322,0.727),Vector2(0.322,0.779),Vector2(0.663,0.779),Vector2(0.690,0.762),Vector2(0.693,0.727)]
		var red_low: Array=[Vector2(0.322,0.666),Vector2(0.322,0.717),Vector2(0.613,0.717),Vector2(0.613,0.666)]
		var clear: Array=[Vector2(0.623,0.666),Vector2(0.623,0.717),Vector2(0.691,0.717),Vector2(0.691,0.666)]
		var amber: Array=[Vector2(0.702,0.666),Vector2(0.702,0.777),Vector2(0.735,0.767),Vector2(0.757,0.673),Vector2(0.740,0.661)]
		_lens_panel(lights,red_top,s,2.259,1.0,0.008,Color(0.78,0.028,0.018,1.0))
		_lens_panel(lights,red_low,s,2.259,1.0,0.007,Color(0.66,0.020,0.018,1.0))
		_lens_panel(lights,clear,s,2.259,1.0,0.007,Color(0.69,0.77,0.74,0.84))
		_lens_panel(lights,amber,s,2.258,1.0,0.008,Color(0.93,0.44,0.05,0.64))
		for z: float in [1.71,1.99]:
			m.box(Vector3(s*0.58,0.218,z),Vector3(0.202,0.112,0.29),Color("353330"))
		var pipe:=Vector3(s*0.59,0.245,2.111)
		m.cylinder(pipe,Vector3.BACK,0.244,0.041,0.051,Color("777872"),28,false)
		m.cylinder(pipe+Vector3.BACK*0.097,Vector3.BACK,0.009,0.043,0.043,Color("08090b"),28)
		Coach.ring(m,pipe+Vector3.BACK*0.125,Vector3.BACK,0.042,0.052,0.003,Color("adaea6"),32)
		Coach.panel(m,Vector3(s*0.738,0.358,2.295-0.094*smoothstep(0.55,0.868,0.738)-0.004),Vector2(0.122,0.042),0.014,0.004,Color("791e1c"))


func _headlamp(m: RefCounted,p: Vector3,r: float,inner: bool) -> void:
	var axis:=Vector3.FORWARD
	m.cylinder(p,axis,0.038,r*1.11,r*1.06,BLACK,32)
	var lens:=p+axis*0.022
	# Reflector bowl and a narrow rolled nickel bezel.
	Coach.ring(m,lens,axis,r*0.86,r*1.02,0.010,Color("979e9d"),32)
	Coach.ring(m,lens,axis,r*0.60,r*0.88,0.005,Color("d1d5cf"),32)
	m.cylinder(lens+axis*0.007,axis,0.007,r*0.85,r*0.83,Color(0.69,0.75,0.77,0.95),32)
	# Convex projector optics, separated from the surrounding reflector.
	Coach.ring(m,lens+axis*0.012,axis,r*0.39,r*0.53,0.003,Color("6b797a"),32)
	m.cylinder(lens+axis*0.016,axis,0.008,r*0.37,r*0.31,Color(0.48,0.59,0.65,0.95) if inner else Color(0.77,0.81,0.76,0.95),24)
	for j in range(-3,4):
		var x:=r*j*0.18
		var h:=sqrt(maxf(0.0,r*r*0.70-x*x))
		if absf(x)<r*0.37: continue
		m.box(lens+axis*0.010+Vector3(x,0,0),Vector3(0.0028,h*2,0.002),Color("a4aba7"))


func _nose(body: RefCounted,m: RefCounted) -> void:
	# The nose is now one continuous fascia integrating a twin-lamp design,
	# grille, painted bumper and valance, with an embossed bonnet above it.
	Coach.panel(m,Vector3(0,0.654,-2.293),Vector2(1.580,0.271),0.048,-0.005,BLACK)
	Coach.panel(m,Vector3(0,0.657,-2.301),Vector2(1.538,0.241),0.035,-0.007,Color("252a30"))
	Coach.panel(m,Vector3(0,0.653,-2.310),Vector2(0.644,0.192),0.028,-0.006,BLACK)
	for j in 7:
		m.box(Vector3(0,0.588+j*0.021,-2.320),Vector3(0.586,0.007,0.009),Color("41494b"))
	for j in range(-6,7):
		m.box(Vector3(j*0.045,0.653,-2.319),Vector3(0.004,0.142,0.008),Color("343b3f"))
	for s: float in [-1,1]:
		_headlamp(m,Vector3(s*0.643,0.657,-2.304),0.114,false)
		_headlamp(m,Vector3(s*0.420,0.657,-2.302),0.087,true)
	_bumper_apron(body,m,false)
	Coach.panel(m,Vector3(0,0.344,-2.353),Vector2(0.718,0.098),0.022,-0.004,BLACK)
	for j in 3:
		m.box(Vector3(0,0.317+j*0.024,-2.361),Vector3(0.656,0.005,0.006),Color("42484b"))
	for s: float in [-1,1]:
		Coach.panel(m,Vector3(s*0.599,0.359,-2.350),Vector2(0.196,0.088),0.020,-0.005,BLACK)
		Coach.panel(m,Vector3(s*0.597,0.368,-2.356),Vector2(0.142,0.031),0.012,-0.005,Color("bd762b"))
		m.beam(Vector3(s*0.545,0.344,-2.356),Vector3(s*0.648,0.344,-2.356),0.005,0.005,Color("566063"))

func _make_wheel(centre: Vector3, s: float) -> void:
	var wheel := Node3D.new()
	add_child(wheel)
	wheels.append(wheel)
	wheel.position = centre
	var mesh := MeshBatch.new()
	Coach.wheel(mesh,s,true)
	mesh.smooth_normals(0.88)
	var rim := mesh.bake(wheel,"Wheel",wheel_finish)
	# The simulated axle/pivot remains at the original hardpoint. Only its
	# graphic tyre/rim is narrower and inset; swapping rims retains this node,
	# and the tyre's longitudinal and vertical radius are not scaled.
	rim.position.x = -s*(VISUAL_FRONT_OFFSET if centre.z<0 else VISUAL_REAR_OFFSET)
	rim.scale.x = VISUAL_WHEEL_WIDTH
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
	ride_height = GT_STATIC_DROP+(float(Catalog.value(fit,"suspension"))-1.0)*0.087
	shell.position.y = ride_height


func pose(travel: float, wheel_angle: float, roll: float, pitch: float, stopping: bool, wheel_offsets := PackedFloat32Array(), heave := 0.0) -> void:
	spin = fmod(spin-travel/0.347,TAU)
	for i in wheels.size():
		var w:=wheels[i]
		w.rotation = Vector3(spin, -wheel_angle if w.position.z<0 else 0.0, 0.0)
		w.position.y = Suspension.WHEEL_Y + (wheel_offsets[i] if i<wheel_offsets.size() else 0.0)
	shell.position.y = ride_height+heave
	shell.rotation.z = roll
	shell.rotation.x = pitch
	brake.set_shader_parameter("braking",1.0 if stopping else 0.0)


func damage(left: int, right: int) -> void:
	var level := Vector2(minf(1.0,sqrt(left/80.0)),minf(1.0,sqrt(right/80.0)))
	if level!=wear:
		wear = level
		for material in [chrome,brake,rust]:
			material.set_shader_parameter("wear",wear)
