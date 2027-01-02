extends RefCounted
## Original NAREK Motor Works service bay. All static props are grouped by
## material, keeping draw calls independent of the number of workshop fittings.
const Batch = preload("../art/mesh_builder.gd")
const WALL := Color("6a706f")
const LOWER := Color("454e50")
const STEEL := Color("41494b")
const CHARCOAL := Color("252b2d")
const BLACK := Color("191d1e")
const GOLD := Color("a98841")
const RED := Color("79382d")
const CHROME := Color("8c9596")
const RUBBER := Color("282a29")
const IVORY := Color("b1aaa0")
const WOOD := Color("75604a")
var concrete = Batch.new()
var metal = Batch.new()
var paint = Batch.new()
var dark = Batch.new()
var chrome = Batch.new()
var rubber = Batch.new()
var lights = Batch.new()
var bay: Node3D

func _texture_material(kind: int, rough: float, metallic: float, variation: float, scale: Vector2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("workshop_surface.gdshader")
	material.set_shader_parameter("surface_color",preload("../art/terrain/surface_color.jpg"))
	material.set_shader_parameter("surface_pbr",preload("../art/terrain/surface_pbr.png"))
	material.set_shader_parameter("surface_kind",kind)
	material.set_shader_parameter("material_rough",rough)
	material.set_shader_parameter("material_metal",metallic)
	material.set_shader_parameter("weathering",variation)
	material.set_shader_parameter("material_scale",scale)
	return material

func build(parent: Node3D) -> void:
	bay = Node3D.new()
	bay.name = "RealisticWorkshop"
	parent.add_child(bay)
	var ground := MeshInstance3D.new()
	ground.name = "ConcreteFloor"
	var slab := PlaneMesh.new()
	slab.size = Vector2(26,25)
	ground.mesh = slab
	var material := ShaderMaterial.new()
	material.shader = preload("floor.gdshader")
	material.set_shader_parameter("surface_color",preload("../art/terrain/surface_color.jpg"))
	material.set_shader_parameter("surface_pbr",preload("../art/terrain/surface_pbr.png"))
	material.set_shader_parameter("aggregate",preload("../art/terrain/asphalt_02_diff_1k.jpg"))
	ground.material_override = material
	bay.add_child(ground)
	_shell()
	_shutter()
	_bench()
	_storage()
	_service_equipment()
	_floor_details()
	concrete.bake(bay,"ConcreteAndPlaster",_texture_material(3,0.83,0.0,0.78,Vector2(0.72,0.72)))
	metal.bake(bay,"IndustrialSteel",_texture_material(4,0.63,0.56,0.59,Vector2(1.24,1.24)))
	paint.bake(bay,"PaintedEquipment",_texture_material(4,0.58,0.14,0.31,Vector2(1.6,1.6)))
	dark.bake(bay,"DarkRecesses",Batch.paint(0.91,0.05))
	chrome.bake(bay,"MachinedHardware",Batch.paint(0.42,0.55))
	rubber.smooth_normals(0.79)
	rubber.bake(bay,"RubberAndCables",Batch.paint(0.88,0.0))
	var emissive := Batch.paint()
	emissive.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lights.bake(bay,"TubeDiffusers",emissive,false)

func _label(text: String, pos: Vector3, px: int, color: Color, scale_m := 0.005) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = px
	label.pixel_size = scale_m
	label.outline_size = 0
	label.modulate = color
	label.double_sided = false
	bay.add_child(label)

func _dot(m: RefCounted, pos: Vector3, r: float, color: Color) -> void:
	m.face(pos+Vector3(-r,-r,0),pos+Vector3(r,-r,0),pos+Vector3(r,r,0),pos+Vector3(-r,r,0),color)

func _bolts(x0: float, x1: float, y: float, z: float, count: int) -> void:
	for i in count:
		chrome.cylinder(Vector3(lerpf(x0,x1,float(i)/maxi(1,count-1)),y,z),Vector3.BACK,0.017,0.017,0.017,CHROME,6)

func _annulus(m: RefCounted, center: Vector3, axis: Vector3, depth: float, inner: float, outer: float, color: Color, sides := 20) -> void:
	var a := axis.cross(Vector3.UP if absf(axis.y)<0.9 else Vector3.FORWARD).normalized()
	var b := axis.cross(a)
	var front := center+axis*depth*0.5
	var rear := center-axis*depth*0.5
	for i in sides:
		var q := TAU*float(i)/sides
		var n := TAU*float(i+1)/sides
		var u := a*cos(q)+b*sin(q)
		var v := a*cos(n)+b*sin(n)
		m.face(front+u*inner,front+u*outer,front+v*outer,front+v*inner,color)
		m.face(rear+v*inner,rear+v*outer,rear+u*outer,rear+u*inner,color)
		m.face(rear+u*outer,rear+v*outer,front+v*outer,front+u*outer,color)
		m.face(rear+v*inner,rear+u*inner,front+u*inner,front+v*inner,color)

func _shell() -> void:
	# Real masonry envelope and lower scuffed paint. Recessed panels and
	# expansion joints are geometry, rather than wall-wide thin toy stripes.
	concrete.box(Vector3(0,2.7,-5.45),Vector3(22,5.4,0.24),WALL)
	concrete.box(Vector3(0,0.63,-5.295),Vector3(22,1.26,0.09),LOWER)
	metal.box(Vector3(0,1.27,-5.235),Vector3(22,0.035,0.035),Color("6d6b5b"))
	for s: float in [-1.0,1.0]:
		concrete.box(Vector3(10.92*s,2.7,0.6),Vector3(0.24,5.4,12.0),WALL)
		concrete.box(Vector3(10.76*s,0.63,0.6),Vector3(0.11,1.26,12.0),LOWER)
		for j in 3:
			# Concrete pilasters with steel mounting bases and I-beam fronts.
			var x := s*(3.05+j*3.72)
			concrete.box(Vector3(x,2.65,-5.20),Vector3(0.38,5.3,0.36),Color("666c6c"))
			metal.box(Vector3(x,2.62,-4.97),Vector3(0.18,5.18,0.12),STEEL)
			metal.box(Vector3(x,2.62,-4.86),Vector3(0.31,5.18,0.07),STEEL)
			metal.box(Vector3(x,0.10,-4.92),Vector3(0.49,0.19,0.41),CHARCOAL)
			for i in [-1.0,1.0]:
				chrome.cylinder(Vector3(x+i*0.16,0.21,-4.79),Vector3.UP,0.032,0.035,0.035,CHROME,6)
		# Multi-pane high workshop windows, with genuinely framed recessed glass.
		var mid := s*5.12
		dark.box(Vector3(mid,3.42,-5.278),Vector3(3.38,0.93,0.035),BLACK)
		for i in 5:
			var x := mid-1.32+i*0.66
			paint.box(Vector3(x,3.42,-5.237),Vector3(0.615,0.83,0.035),Color("4d676f") if i%2==0 else Color("415960"))
			# A softened upper reflection and lower dark transom.
			lights.box(Vector3(x,3.63,-5.209),Vector3(0.58,0.055,0.013),Color("8b9c97"))
			metal.box(Vector3(x,3.29,-5.181),Vector3(0.66,0.032,0.04),CHARCOAL)
		for dx in [-1.67,-1.0,-0.33,0.33,1.0,1.67]:
			metal.box(Vector3(mid+dx,3.42,-5.154),Vector3(0.055,0.96,0.09),STEEL)
		for y in [2.95,3.89]:
			metal.box(Vector3(mid,y,-5.153),Vector3(3.39,0.068,0.11),STEEL)
		metal.box(Vector3(mid,2.91,-5.115),Vector3(3.49,0.048,0.19),CHROME)
		# Cable trays with visible wall brackets and a horizontal conduit.
		for y in [2.68,4.27]:
			metal.cylinder(Vector3(s*6.65,y,-5.12),Vector3.RIGHT,6.62,0.031,0.031,STEEL,12)
			for i in 5:
				metal.box(Vector3(s*(3.4+i*1.40),y,-5.12),Vector3(0.048,0.13,0.16),CHROME)
	# Ceiling and believable roof trusses with continuous practical fixtures.
	concrete.box(Vector3(0,5.07,0.5),Vector3(22,0.16,12),Color("545c5b"))
	for z in [-4.20,-0.46,3.45]:
		metal.box(Vector3(0,4.68,z),Vector3(21.7,0.16,0.30),STEEL)
		metal.box(Vector3(0,4.52,z),Vector3(21.7,0.10,0.42),CHARCOAL)
		for side: float in [-1.0,1.0]:
			metal.beam(Vector3(side*5.1,4.53,z),Vector3(side*8.8,5.0,z),0.12,0.12,STEEL)
			for x in [1.88,5.72]:
				var p := Vector3(side*x,4.19,z)
				metal.box(p+Vector3.UP*0.045,Vector3(3.0,0.12,0.27),CHARCOAL)
				lights.box(p-Vector3.UP*0.04,Vector3(2.8,0.06,0.19),Color("eef1e5"))
				for dx in [-1.29,1.29]:
					metal.beam(p+Vector3(dx,0.11,0),p+Vector3(dx,0.35,0),0.025,0.025,STEEL)

func _shutter() -> void:
	var p := Vector3(0,0,-5.05)
	dark.box(p+Vector3(0,1.84,-0.093),Vector3(5.76,3.69,0.14),BLACK)
	# Narrow articulated slats with recessed gasket lines and folded lips.
	for i in 30:
		var y := 0.075+0.121*i
		var tint := Color("50585b").lerp(Color("3b4548"),0.12*(i%4))
		metal.box(p+Vector3(0,y,0),Vector3(5.34,0.106,0.081),tint)
		metal.box(p+Vector3(0,y-0.041,0.044),Vector3(5.35,0.019,0.019),Color("646d6f"))
		dark.box(p+Vector3(0,y-0.059,0.012),Vector3(5.32,0.009,0.018),BLACK)
	metal.box(p+Vector3(0,0.054,0.045),Vector3(5.44,0.098,0.09),CHARCOAL)
	for x in [-2.76,2.76]:
		metal.box(p+Vector3(x,1.83,0.10),Vector3(0.20,3.66,0.23),STEEL)
		metal.box(p+Vector3(x,1.83,0.23),Vector3(0.08,3.65,0.05),CHROME)
		for i in 7:
			chrome.cylinder(p+Vector3(x,0.27+i*0.51,0.26),Vector3.BACK,0.025,0.027,0.027,CHROME,6)
	metal.box(p+Vector3(0,3.68,0.12),Vector3(5.83,0.24,0.32),CHARCOAL)
	metal.box(p+Vector3(2.40,3.61,0.27),Vector3(0.48,0.32,0.24),STEEL)
	metal.cylinder(p+Vector3(2.12,3.60,0.26),Vector3.RIGHT,0.26,0.11,0.11,CHROME,16)
	# Door threshold and genuine metal pull handles.
	metal.box(p+Vector3(0,0.017,0.19),Vector3(5.48,0.028,0.39),STEEL)
	for x in [-0.36,0.36]:
		metal.box(p+Vector3(x,0.42,0.083),Vector3(0.24,0.045,0.045),CHROME)
		metal.box(p+Vector3(x-0.10,0.42,0.05),Vector3(0.04,0.06,0.07),CHROME)
		metal.box(p+Vector3(x+0.10,0.42,0.05),Vector3(0.04,0.06,0.07),CHROME)
	# Original shop branding on a restrained metal plaque hung from rails.
	var sign := Vector3(0,1.98,-4.80)
	metal.box(sign,Vector3(3.04,0.67,0.08),CHARCOAL)
	metal.box(sign+Vector3(0,0,0.049),Vector3(2.98,0.59,0.018),Color("3b4040"))
	_bolts(-1.38,1.38,sign.y-0.24,sign.z+0.071,4)
	_label("N A R E K",sign+Vector3(0,0.065,0.072),64,Color("f2eee0"),0.005)
	_label("M O T O R   W O R K S",sign+Vector3(0,-0.16,0.073),21,Color("c2a56c"),0.005)
	for s in [-1.0,1.0]:
		for i in 3:
			paint.box(sign+Vector3(s*(1.12+i*0.092),0.05,0.075),Vector3(0.047,0.255,0.017),GOLD,Basis(Vector3.BACK,-0.29))
	# Door control and steel conduit, realistic rather than yellow wall stripes.
	metal.box(Vector3(3.17,1.31,-4.72),Vector3(0.29,0.44,0.18),CHARCOAL)
	for i in 3:
		chrome.cylinder(Vector3(3.17,1.19+i*0.09,-4.612),Vector3.BACK,0.021,0.031,0.031,RED if i==0 else CHROME,12)
	metal.cylinder(Vector3(3.17,2.23,-4.77),Vector3.UP,1.42,0.023,0.023,STEEL,12)

func _bench() -> void:
	var p := Vector3(-4.73,0,-4.37)
	# Steel bench with a dark laminated top, drawer face gaps, folded hardware.
	metal.box(p+Vector3(0,0.48,0),Vector3(2.85,0.90,0.83),CHARCOAL)
	metal.box(p+Vector3(0,0.955,0),Vector3(2.99,0.10,0.96),STEEL)
	paint.box(p+Vector3(0,1.03,0.01),Vector3(3.03,0.055,0.98),WOOD)
	for x in [-1.33,1.33]:
		metal.box(p+Vector3(x,0.16,0),Vector3(0.13,0.32,0.84),CHARCOAL)
	for i in 2:
		var x := -0.73+float(i)*1.46
		for j in 5:
			var pos := p+Vector3(x,0.19+j*0.145,0.425)
			paint.box(pos,Vector3(1.37,0.123,0.054),RED.lerp(Color("8c4334"),float((j+i)%3)*0.16))
			metal.box(pos+Vector3(0,0.034,0.035),Vector3(1.28,0.021,0.031),STEEL)
			chrome.box(pos+Vector3(0,0.021,0.057),Vector3(1.14,0.025,0.035),CHROME)
			for dx in [-0.49,0.49]:
				metal.box(pos+Vector3(dx,0.015,0.037),Vector3(0.05,0.046,0.05),CHARCOAL)
	# Perforated pegboard, metal border and rows of real tool silhouettes.
	var board := p+Vector3(0,1.67,-0.418)
	metal.box(board,Vector3(2.91,1.11,0.07),STEEL)
	for i in 32:
		for j in 11:
			_dot(dark,board+Vector3(-1.34+i*0.086,-0.45+j*0.086,0.039),0.011,BLACK)
	for y in [-0.56,0.56]:
		metal.box(board+Vector3(0,y,0.041),Vector3(2.96,0.05,0.07),CHARCOAL)
	for x in [-1.47,1.47]:
		metal.box(board+Vector3(x,0,0.041),Vector3(0.052,1.13,0.07),CHARCOAL)
	for i in 7:
		var top := p+Vector3(-1.17+0.219*i,1.98,-0.315)
		_wrench(top,0.24+i*0.029)
	for i in 4:
		var top := p+Vector3(0.41+i*0.19,1.91,-0.31)
		chrome.cylinder(top+Vector3.DOWN*0.18,Vector3.UP,0.31,0.014,0.014,CHROME,10)
		rubber.cylinder(top+Vector3.DOWN*0.27,Vector3.UP,0.16,0.036,0.036,RED if i%2 else Color("a77931"),12)
		chrome.cylinder(top,Vector3.BACK,0.034,0.021,0.021,CHROME,8)
	# Socket rail, spare sockets and bench vise bolted to the countertop.
	metal.box(p+Vector3(-0.49,1.24,-0.285),Vector3(1.35,0.055,0.09),STEEL)
	for i in 10:
		chrome.cylinder(p+Vector3(-1.08+i*0.125,1.29,-0.22),Vector3.UP,0.085+0.006*i,0.033+0.002*i,0.034+0.002*i,CHROME,12)
	var vise := p+Vector3(-1.08,1.09,0.24)
	chrome.cylinder(vise+Vector3.UP*0.028,Vector3.UP,0.067,0.152,0.152,CHROME,20)
	paint.box(vise+Vector3.UP*0.14,Vector3(0.32,0.20,0.32),Color("485d63"))
	metal.box(vise+Vector3(-0.11,0.27,0.0),Vector3(0.12,0.12,0.27),STEEL)
	metal.box(vise+Vector3(0.13,0.27,0),Vector3(0.12,0.12,0.27),STEEL)
	chrome.box(vise+Vector3(-0.049,0.29,0),Vector3(0.027,0.068,0.25),CHROME)
	chrome.box(vise+Vector3(0.07,0.29,0),Vector3(0.027,0.068,0.25),CHROME)
	chrome.cylinder(vise+Vector3(0.28,0.15,0),Vector3.RIGHT,0.25,0.023,0.023,CHROME,12)
	chrome.cylinder(vise+Vector3(0.38,0.15,0),Vector3.BACK,0.26,0.018,0.018,CHROME,12)
	# Fluid bottles grouped with authentic shapes and labels.
	for i in 4:
		var q := p+Vector3(0.39+i*0.22,1.185,-0.05+(i%2)*0.05)
		paint.box(q,Vector3(0.13,0.25+0.025*i,0.16),Color("635c40") if i%2==0 else Color("444f55"))
		paint.box(q+Vector3.UP*(0.137+0.012*i),Vector3(0.080,0.045,0.086),Color("323a3f"))
		rubber.cylinder(q+Vector3.UP*(0.17+0.012*i),Vector3.UP,0.045,0.043,0.043,RUBBER,12)
		paint.box(q+Vector3.BACK*0.086,Vector3(0.107,0.103,0.014),IVORY)
	for i in 3:
		var q := p+Vector3(-0.31+i*0.19,1.24,0.08)
		metal.cylinder(q,Vector3.UP,0.35,0.056,0.056,CHROME,18)
		paint.cylinder(q+Vector3.UP*0.02,Vector3.UP,0.22,0.057,0.057,Color("4f7474").lerp(RED,0.4*i),18,false)
		rubber.cylinder(q+Vector3.UP*0.198,Vector3.UP,0.045,0.045,0.045,RUBBER,12)
	# Overhead cabinet and illuminated under-shelf work light.
	metal.box(p+Vector3(0,2.42,-0.245),Vector3(2.96,0.42,0.46),CHARCOAL)
	for i in 3:
		var q := p+Vector3(-0.98+i*0.98,2.42,0.006)
		paint.box(q,Vector3(0.933,0.37,0.045),STEEL)
		chrome.box(q+Vector3(0,-0.132,0.04),Vector3(0.41,0.024,0.04),CHROME)
	lights.box(p+Vector3(0,2.19,-0.15),Vector3(2.68,0.035,0.085),Color("f4e1b8"))
	_label("SERVICE / TOOLS",p+Vector3(0,2.43,0.038),18,Color("9bada9"),0.004)

func _wrench(top: Vector3, length_m: float) -> void:
	_annulus(chrome,top,Vector3.BACK,0.026,0.032,0.059,CHROME,14)
	chrome.beam(top+Vector3.DOWN*0.042,top+Vector3.DOWN*(length_m-0.055),0.039,0.025,CHROME)
	var base := top+Vector3.DOWN*(length_m-0.034)
	chrome.beam(base+Vector3(-0.043,-0.043,0),base+Vector3(-0.024,0.020,0),0.033,0.027,CHROME)
	chrome.beam(base+Vector3(0.043,-0.043,0),base+Vector3(0.024,0.020,0),0.033,0.027,CHROME)
	chrome.box(base+Vector3.UP*0.02,Vector3(0.075,0.04,0.03),CHROME)

func _rack_tyre(center: Vector3, axis: Vector3, radius: float, width: float) -> void:
	# True hollow tyres in the rack; open sidewalls, rounded shoulders and
	# light circumferential tread. Avoid copying the player wheel assembly.
	var a := axis.cross(Vector3.UP).normalized()
	var b := axis.cross(a)
	var rings := [[-0.50,0.65],[-0.50,0.78],[-0.47,0.91],[-0.35,0.985],[-0.24,1.0],[0.0,1.0],[0.24,1.0],[0.35,0.985],[0.47,0.91],[0.50,0.78],[0.50,0.65]]
	var steps := 24
	for i in steps:
		var q := TAU*float(i)/steps
		var n := TAU*float(i+1)/steps
		var u := a*cos(q)+b*sin(q)
		var v := a*cos(n)+b*sin(n)
		for j in range(rings.size()):
			var k := (j+1)%rings.size()
			var r: Array = rings[j]
			var t: Array = rings[k]
			var p0 := center+axis*float(r[0])*width+u*float(r[1])*radius
			var p1 := center+axis*float(r[0])*width+v*float(r[1])*radius
			var p2 := center+axis*float(t[0])*width+v*float(t[1])*radius
			var p3 := center+axis*float(t[0])*width+u*float(t[1])*radius
			var color := RUBBER.lerp(Color("40403b"),0.11+0.04*(i%3))
			if j in [4,5] and i%3==0: color=Color("202120")
			rubber.face(p0,p1,p2,p3,color)

func _storage() -> void:
	var p := Vector3(4.83,0,-4.30)
	# Uprights, shelf channels, diagonal bracing, painted end tags and welds.
	for x in [-1.34,1.34]:
		for z in [-0.42,0.42]:
			metal.box(p+Vector3(x,1.52,z),Vector3(0.082,3.04,0.082),STEEL)
			metal.box(p+Vector3(x,0.039,z),Vector3(0.17,0.064,0.17),CHARCOAL)
		metal.beam(p+Vector3(x,0.16,-0.42),p+Vector3(x,2.87,0.42),0.045,0.045,STEEL)
	for y in [0.20,1.24,2.32,2.94]:
		metal.box(p+Vector3(0,y,0),Vector3(2.76,0.075,0.91),STEEL)
		metal.box(p+Vector3(0,y-0.018,0.465),Vector3(2.75,0.12,0.05),Color("786b43"))
		_bolts(p.x-1.24,p.x+1.24,y,p.z+0.499,5)
	for j in 2:
		for i in 7:
			var center := p+Vector3(-1.10+i*0.347,0.64+j*1.04,0.01)
			_rack_tyre(center,Vector3.RIGHT,0.393 if (i+j)%3 else 0.354,0.263+0.012*((i+j)%3))
	# Upper shelf: spare cardboard boxes and a plastic case with actual latches.
	for i in 3:
		var q := p+Vector3(-0.86+i*0.67,2.57,0)
		paint.box(q,Vector3(0.58,0.42,0.68),Color("786347") if i!=1 else Color("48595a"))
		paint.box(q+Vector3(0,0,0.345),Vector3(0.20,0.105,0.008),IVORY)
		dark.box(q+Vector3(0,0.215,0),Vector3(0.055,0.012,0.66),CHARCOAL)
	_label("TYRES / PARTS",p+Vector3(0,2.28,0.506),19,IVORY,0.004)
	# Two leaning spare tyres with full sidewall holes, distinct from rack.
	_rack_tyre(Vector3(6.73,0.39,-4.28),Vector3.BACK,0.39,0.24)
	_rack_tyre(Vector3(7.19,0.39,-4.58),Vector3.BACK,0.39,0.24)
	# Utility notice panel and fire extinguisher.
	metal.box(Vector3(7.40,2.20,-5.045),Vector3(0.85,0.58,0.045),STEEL)
	_label("04",Vector3(7.4,2.23,-5.009),69,Color("d1be85"),0.006)
	_label("BAY / SERVICE",Vector3(7.4,1.95,-5.008),19,IVORY,0.004)
	var extinguisher := Vector3(6.62,0.91,-4.88)
	paint.cylinder(extinguisher,Vector3.UP,0.50,0.11,0.11,RED,18)
	paint.cylinder(extinguisher+Vector3.UP*0.283,Vector3.UP,0.07,0.11,0.063,RED,18)
	metal.cylinder(extinguisher+Vector3.UP*0.328,Vector3.UP,0.045,0.052,0.052,CHROME,10)
	chrome.box(extinguisher+Vector3(0,0.38,0.0),Vector3(0.19,0.034,0.057),CHROME)
	rubber.beam(extinguisher+Vector3(0.075,0.32,0),extinguisher+Vector3(0.20,0.09,0.04),0.026,0.026,RUBBER)
	paint.box(extinguisher+Vector3.BACK*0.113,Vector3(0.145,0.19,0.012),IVORY)

func _service_equipment() -> void:
	# Lift columns frame the working area, deliberately behind/away from the
	# car and touch targets. Arms are stowed along the rear wall.
	for side: float in [-1.0,1.0]:
		var p := Vector3(3.15*side,0,-3.24)
		metal.box(p+Vector3(0,0.08,0),Vector3(0.64,0.15,0.86),CHARCOAL)
		paint.box(p+Vector3(0,1.62,0),Vector3(0.32,3.17,0.39),Color("59666a"))
		metal.box(p+Vector3(0,1.60,0.23),Vector3(0.18,3.06,0.075),CHARCOAL)
		chrome.box(p+Vector3(0,1.55,0.277),Vector3(0.075,2.84,0.036),CHROME)
		paint.box(p+Vector3(0,2.93,0.05),Vector3(0.36,0.32,0.45),STEEL)
		paint.box(p+Vector3(side*0.03,0.35,0.255),Vector3(0.30,0.44,0.12),GOLD)
		for j in 3:
			dark.box(p+Vector3(side*0.03,0.22+j*0.14,0.32),Vector3(0.28,0.038,0.020),BLACK,Basis(Vector3.BACK,-0.38))
		metal.beam(p+Vector3(0,0.23,-0.15),p+Vector3(side*0.28,0.23,-1.19),0.13,0.09,STEEL)
		metal.beam(p+Vector3(0,0.23,0.14),p+Vector3(side*0.32,0.23,-0.91),0.11,0.075,STEEL)
		rubber.cylinder(p+Vector3(side*0.28,0.30,-1.19),Vector3.UP,0.072,0.112,0.112,RUBBER,16)
		for x in [-0.20,0.20]:
			for z in [-0.30,0.30]:
				chrome.cylinder(p+Vector3(x,0.168,z),Vector3.UP,0.036,0.05,0.05,CHROME,6)
	_label("LIFT",Vector3(-3.15,2.60,-2.943),18,Color("c6c9c3"),0.004)
	# Hydraulic power unit on far side of the lift.
	var pump := Vector3(3.44,1.43,-3.35)
	metal.box(pump,Vector3(0.27,0.48,0.28),STEEL)
	metal.cylinder(pump+Vector3.UP*0.32,Vector3.UP,0.27,0.115,0.115,CHROME,16)
	rubber.beam(pump+Vector3.BACK*0.15,pump+Vector3(0.18,-0.31,0.18),0.035,0.035,RUBBER)
	rubber.beam(pump+Vector3(0.18,-0.31,0.18),Vector3(3.24,0.65,-3.22),0.035,0.035,RUBBER)
	# Low trolley jack with wheeled chassis and long, angled handle.
	var jack := Vector3(-4.04,0,-2.83)
	paint.box(jack+Vector3(0,0.092,0),Vector3(0.28,0.15,0.78),RED)
	for x in [-0.15,0.15]:
		for z in [-0.28,0.26]:
			rubber.cylinder(jack+Vector3(x,0.06,z),Vector3.RIGHT,0.07,0.060,0.060,RUBBER,14)
	metal.beam(jack+Vector3(0,0.145,0.25),jack+Vector3(0,0.32,-0.26),0.11,0.075,STEEL)
	chrome.cylinder(jack+Vector3(0,0.33,-0.25),Vector3.UP,0.043,0.10,0.10,CHROME,16)
	metal.beam(jack+Vector3(0,0.12,0.28),jack+Vector3(0,0.86,0.67),0.039,0.039,CHROME)
	rubber.beam(jack+Vector3(0,0.86,0.67),jack+Vector3(0,1.13,0.83),0.052,0.052,RUBBER)
	# Horizontal compressed-air tank with real end caps, motor, gauges and hose.
	var air := Vector3(-7.16,0.53,-3.85)
	paint.cylinder(air,Vector3.RIGHT,1.02,0.32,0.32,Color("52656a"),24)
	for s in [-1.0,1.0]:
		paint.cylinder(air+Vector3.RIGHT*s*0.54,Vector3.RIGHT*s,0.14,0.32,0.23,Color("52656a"),24)
		rubber.cylinder(air+Vector3(s*0.34,-0.33,0.28),Vector3.BACK,0.10,0.15,0.15,RUBBER,18)
		metal.box(air+Vector3(s*0.31,-0.43,-0.20),Vector3(0.15,0.19,0.16),STEEL)
	metal.box(air+Vector3.UP*0.33,Vector3(0.56,0.085,0.40),CHARCOAL)
	metal.cylinder(air+Vector3(-0.16,0.47,0),Vector3.RIGHT,0.27,0.145,0.145,STEEL,18)
	for j in 5:
		metal.cylinder(air+Vector3(-0.26+j*0.05,0.47,0),Vector3.RIGHT,0.014,0.162,0.162,CHROME,18)
	metal.cylinder(air+Vector3(0.18,0.56,0),Vector3.UP,0.22,0.105,0.105,STEEL,16)
	chrome.cylinder(air+Vector3(0.31,0.66,0.13),Vector3.BACK,0.044,0.074,0.074,CHROME,16)
	paint.cylinder(air+Vector3(0.31,0.66,0.157),Vector3.BACK,0.012,0.058,0.058,IVORY,16)
	dark.beam(air+Vector3(0.31,0.66,0.168),air+Vector3(0.34,0.69,0.168),0.006,0.006,BLACK)
	for i in 4:
		var center := Vector3(-7.18,0.78,-4.65+i*0.025)
		var n := 24
		for j in n:
			var a := TAU*j/n
			var b := TAU*(j+1)/n
			rubber.beam(center+Vector3(cos(a)*0.29,sin(a)*0.29,0),center+Vector3(cos(b)*0.29,sin(b)*0.29,0),0.024,0.024,Color("3b3930"))
	# Electrical socket and industrial waste drums at the far work bay.
	for i in 2:
		var p := Vector3(8.11+0.57*i,0.45,-4.45)
		paint.cylinder(p,Vector3.UP,0.89,0.25,0.25,Color("505b5b").lerp(Color("716542"),i),24)
		for dy in [-0.36,0.0,0.36]:
			metal.cylinder(p+Vector3.UP*dy,Vector3.UP,0.036,0.26,0.26,STEEL,24,false)
		chrome.cylinder(p+Vector3(0.095,0.46,0),Vector3.UP,0.041,0.044,0.044,CHROME,10)
		paint.box(p+Vector3.BACK*0.254,Vector3(0.20,0.16,0.009),IVORY)

func _floor_details() -> void:
	# Functional trench drain along the rear working area.
	dark.box(Vector3(0,0.006,-3.87),Vector3(5.45,0.012,0.21),BLACK)
	for i in 50:
		metal.box(Vector3(-2.57+i*0.105,0.018,-3.87),Vector3(0.042,0.017,0.18),STEEL)
	for z in [-3.98,-3.76]:
		metal.box(Vector3(0,0.013,z),Vector3(5.46,0.020,0.035),CHROME)
	# Floor-mounted wheel chock and rubber anti-fatigue mat beneath tools.
	rubber.box(Vector3(-4.75,0.011,-3.55),Vector3(2.83,0.021,0.77),RUBBER)
	for x in range(22):
		metal.box(Vector3(-6.04+x*0.122,0.024,-3.55),Vector3(0.04,0.006,0.64),Color("373a38"))
