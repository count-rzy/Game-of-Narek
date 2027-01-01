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
const VISUAL_WHEEL_WIDTH := 0.76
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
	glass.set_shader_parameter("pines",preload("terrain/pine_impostors.png"))
	glass.set_shader_parameter("premium",true)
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


# A curved, closed bumper section follows the sheet metal into the quarters.
# Its elliptical section has real rolled edges rather than a rectangular bar.
func _rolled_bar(m: RefCounted,path: PackedVector3Array,half_height: float,half_depth: float,tint: Color) -> void:
	var start: int=m.verts.size()
	const SIDES := 16
	for i in path.size():
		var axis: Vector3=(path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var out:=axis.cross(Vector3.UP).normalized()
		var taper:=0.52+0.48*smoothstep(0.0,2.0,minf(i,path.size()-1-i))
		for j in SIDES:
			var a:=TAU*j/SIDES
			var normal: Vector3=(Vector3.UP*cos(a)/half_height+out*sin(a)/half_depth).normalized()
			m.verts.append(path[i]+Vector3.UP*cos(a)*half_height*taper+out*sin(a)*half_depth*taper)
			m.normals.append(normal)
			m.colours.append(tint)
			if i==0: continue
			var k:=posmod(j+1,SIDES)
			var first:=start+(i-1)*SIDES
			var next:=start+i*SIDES
			m.indices.append_array([first+j,next+k,first+k,first+j,next+j,next+k])
	# Planar end caps close the small rolled section.
	for i: int in [0,path.size()-1]:
		var row:=start+i*SIDES
		for j in SIDES:
			var k:=posmod(j+1,SIDES)
			if i==0: m.face(path[i],m.verts[row+j],m.verts[row+k],path[i],tint)
			else: m.face(path[i],m.verts[row+k],m.verts[row+j],path[i],tint)


func _bumper(m: RefCounted,rear: bool) -> void:
	var sign_z:=1.0 if rear else -1.0
	var y:=0.407 if rear else 0.369
	var extent:=2.255 if rear else 2.333
	var path:=PackedVector3Array()
	for j in 29:
		var x:=lerpf(-0.88,0.88,j/28.0)
		var corner:=smoothstep(0.57,0.88,absf(x))
		var z:=sign_z*(extent-corner*0.174)
		path.append(Vector3(x,y+corner*0.025,z))
	_rolled_bar(m,path,0.050,0.052,CHROME)
	var rubber:=PackedVector3Array()
	for p in path: rubber.append(p+Vector3.BACK*sign_z*0.043+Vector3.UP*0.003)
	_rolled_bar(m,rubber,0.019,0.013,RUBBER)
	# Short discrete black mounting pads instead of projecting blocks.
	for s: float in [-1,1]:
		m.box(Vector3(s*0.48,y-0.018,sign_z*(extent-0.087)),Vector3(0.21,0.092,0.15),BLACK)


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
	# The rounded painted end cap is now part of the body loft. Leave its
	# tapered quarters visible: no enormous black slab across the entire tail.
	Coach.panel(m,Vector3(0,0.697,2.231),Vector2(0.507,0.166),0.031,0.009,BLACK)
	Coach.plate(shell,m,Vector3(0,0.689,2.244),"N A R E K")
	Coach.panel(m,Vector3(0,0.801,2.246),Vector2(0.26,0.026),0.012,0.008,TRIM)
	_bumper(m,true)
	# Recessed swept lozenges: two red bands, a clear reversing lens and an
	# outer amber turn unit. Curved optic housings follow the actual rear skin.
	var contour: Array=[Vector2(0.28,0.697),Vector2(0.308,0.778),Vector2(0.392,0.798),Vector2(0.619,0.789),Vector2(0.736,0.744),Vector2(0.759,0.674),Vector2(0.713,0.632),Vector2(0.326,0.646)]
	for s: float in [-1,1]:
		_lens_panel(m,contour,s,2.228,1.0,0.018,BLACK)
		_lens_panel(m,contour,s,2.246,0.96,0.012,CHROME,true)
		var main_top: Array=[Vector2(0.334,0.717),Vector2(0.352,0.781),Vector2(0.601,0.774),Vector2(0.655,0.737),Vector2(0.631,0.712)]
		var main_low: Array=[Vector2(0.336,0.664),Vector2(0.341,0.707),Vector2(0.632,0.702),Vector2(0.658,0.669),Vector2(0.612,0.649)]
		var amber: Array=[Vector2(0.645,0.753),Vector2(0.711,0.730),Vector2(0.730,0.682),Vector2(0.699,0.653),Vector2(0.658,0.664)]
		var reverse: Array=[Vector2(0.302,0.685),Vector2(0.326,0.724),Vector2(0.342,0.716),Vector2(0.332,0.666),Vector2(0.311,0.668)]
		_lens_panel(lights,main_top,s,2.253,1.0,0.016,Color(0.83,0.043,0.026,1.0))
		_lens_panel(lights,main_low,s,2.253,1.0,0.013,Color(0.70,0.033,0.024,1.0))
		_lens_panel(lights,amber,s,2.252,1.0,0.013,Color(0.97,0.46,0.052,0.64))
		_lens_panel(lights,reverse,s,2.253,1.0,0.011,Color(0.76,0.78,0.71,0.84))
		# Optical facets and tiny retainers have real depth, the prism pattern
		# is expressed in the lamp shader instead of huge painted grid lines.
		for x in [0.316,0.700]:
			m.cylinder(Vector3(s*x,0.756 if x<0.5 else 0.673,2.259),Vector3.BACK,0.006,0.0045,0.0045,HUB,8)
		var marker:=Vector3(s*0.703,0.318,2.206)
		Coach.panel(m,marker,Vector2(0.124,0.043),0.014,0.009,Color("791b1a"))
		# The exhaust is a twin stainless outlet with actual bored ends, not four
		# identical protruding toy tubes. Mufflers are tucked under the floor.
		m.box(Vector3(s*0.54,0.22,1.74),Vector3(0.245,0.13,0.52),Color("443d36"))
		var pipe:=Vector3(s*0.58,0.252,2.105)
		m.cylinder(pipe,Vector3.BACK,0.260,0.049,0.054,Color("8a8880"),28,false)
		m.cylinder(pipe+Vector3.BACK*0.102,Vector3.BACK,0.009,0.045,0.045,Color("08090b"),28)
		Coach.ring(m,pipe+Vector3.BACK*0.133,Vector3.BACK,0.044,0.054,0.003,EDGE,28)
	m.beam(Vector3(-0.823,0.957,1.82),Vector3(-0.838,1.242,1.95),0.004,0.005,BLACK)


func _nose(body: RefCounted,m: RefCounted) -> void:
	# The nose is a low sculpted panel, with separate recessed round lamps and
	# a smaller grille on the fascia. Painted shoulders roll into the front.
	Coach.panel(m,Vector3(0,0.619,-2.294),Vector2(0.895,0.211),0.035,-0.014,BLACK)
	Coach.panel(m,Vector3(0,0.619,-2.309),Vector2(0.864,0.188),0.031,-0.008,Color("24262a"))
	for j in 6:
		m.box(Vector3(0,0.554+j*0.025,-2.325),Vector3(0.798,0.007,0.012),HUB)
	for j in range(-6,7):
		m.box(Vector3(j*0.058,0.619,-2.326),Vector3(0.005,0.153,0.009),Color("3b3c3c"))
	for s: float in [-1,1]:
		m.cylinder(Vector3(s*0.604,0.617,-2.291),Vector3.FORWARD,0.032,0.132,0.126,BLACK,32)
		Coach.lamps(m,m,Vector3(s*0.604,0.617,-2.302),Vector3.FORWARD,0.116,false)
		Coach.panel(m,Vector3(s*0.650,0.434,-2.304),Vector2(0.171,0.052),0.016,-0.012,Color("b68742"))
		for j in 4:
			m.box(Vector3(s*(0.45+j*0.073),0.285,-2.265),Vector3(0.045,0.059,0.025),BLACK)
	_bumper(m,false)
	Coach.panel(m,Vector3(0,0.26,-2.274),Vector2(0.79,0.082),0.023,-0.011,BLACK)
	for j in 7:
		m.box(Vector3(-0.31+j*0.103,0.260,-2.288),Vector3(0.008,0.052,0.012),Color("444344"))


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
	ride_height = (float(Catalog.value(fit,"suspension"))-1.0)*0.087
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


func set_weather(wetness: float,cloud: float) -> void:
	for material in [rust,glass]:
		material.set_shader_parameter("wetness",clampf(wetness,0.0,1.0))
		material.set_shader_parameter("weather_cloud",clampf(cloud,0.0,1.0))
