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
var prints = Batch.new()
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
	if kind==4: material.set_shader_parameter("brushed",0.46)
	return material

func build(parent: Node3D) -> ShaderMaterial:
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
	material.set_shader_parameter("floor_masks",preload("../art/garage/floor_masks.png"))
	ground.material_override = material
	bay.add_child(ground)
	_shell()
	_shutter()
	_mount_props()
	_service_equipment()
	_floor_details()
	concrete.bake(bay,"ConcreteAndPlaster",_texture_material(3,0.83,0.0,0.78,Vector2(0.72,0.72)))
	metal.bake(bay,"IndustrialSteel",_texture_material(4,0.63,0.56,0.59,Vector2(1.24,1.24)))
	paint.smooth_normals(0.89)
	var enamel := _texture_material(3,0.48,0.23,0.44,Vector2(1.6,1.6))
	enamel.set_shader_parameter("brushed",0.72)
	enamel.set_shader_parameter("normal_strength",0.29)
	paint.bake(bay,"PaintedEquipment",enamel)
	dark.bake(bay,"DarkRecesses",Batch.paint(0.91,0.05))
	chrome.bake(bay,"MachinedHardware",Batch.paint(0.42,0.55))
	rubber.smooth_normals(0.79)
	rubber.bake(bay,"RubberAndCables",Batch.paint(0.88,0.0))
	var emissive := Batch.paint()
	emissive.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lights.bake(bay,"TubeDiffusers",emissive,false)
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = preload("../art/garage/workshop_prints.png")
	paper.roughness = 0.72
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	prints.bake(bay,"NarekPrints",paper,false)
	return material

# One opaque atlas for artwork on metal and paper. Source rectangles are
# inset by two texels to keep adjacent designs out of the filtered edges.
func _print_at(p: Vector3, width: float, rect: Rect2, roll := 0.0) -> void:
	var basis := Basis(Vector3.BACK,roll)
	var x := basis.x*width*0.5
	var y := basis.y*width*rect.size.y/rect.size.x*0.5
	prints.face(p-x-y,p+x-y,p+x+y,p-x+y,Color.WHITE)
	var lo := (rect.position+Vector2(2,2))/1024.0
	var hi := (rect.end-Vector2(2,2))/1024.0
	prints.uvs.append_array([Vector2(lo.x,hi.y),hi,Vector2(hi.x,lo.y),lo])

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
			# Diffuse daylight falls off near the dusty sill. Vertex tints keep
			# the clerestory in the same unlit batch as the ceiling tubes.
			var edge := 0.307
			lights.face(Vector3(x-edge,3.005,-5.22),Vector3(x+edge,3.005,-5.22),
				Vector3(x+edge,3.835,-5.22),Vector3(x-edge,3.835,-5.22),Color("bdddef"))
			var sill := Color("698798") if i%2==0 else Color("7997a1")
			lights.colours[-4] = sill
			lights.colours[-3] = sill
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
				lights.box(p-Vector3.UP*0.04,Vector3(2.8,0.06,0.19),Color("ffe9c1"))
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
	# Enamel plate on the roll-up door. Shallow rails hold it off the slats.
	var sign := Vector3(0,2.25,-4.86)
	for x in [-1.41,1.41]:
		metal.box(sign+Vector3(x,0,-0.09),Vector3(0.065,1.15,0.10),CHARCOAL)
	metal.box(sign,Vector3(3.52,1.24,0.09),CHARCOAL)
	_print_at(sign+Vector3.BACK*0.048,3.46,Rect2(0,0,1024,352))
	for y in [-0.54,0.54]:
		_bolts(-1.66,1.66,sign.y+y,sign.z+0.052,2)
	# Door control and steel conduit, realistic rather than yellow wall stripes.
	metal.box(Vector3(3.17,1.31,-4.72),Vector3(0.29,0.44,0.18),CHARCOAL)
	for i in 3:
		chrome.cylinder(Vector3(3.17,1.19+i*0.09,-4.612),Vector3.BACK,0.021,0.031,0.031,RED if i==0 else CHROME,12)
	metal.cylinder(Vector3(3.17,2.23,-4.77),Vector3.UP,1.42,0.023,0.023,STEEL,12)

func _mount_props() -> void:
	var props := preload("../art/garage/Narek-Workshop-Props.glb").instantiate()
	props.name = "BlenderServiceEquipment"
	bay.add_child(props)
	for node in props.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var material := part.mesh.surface_get_material(0) as StandardMaterial3D
		if material==null: continue
		var title := material.resource_name.to_lower().replace("_"," ")
		if "tyre casing" in title:
			var tyre := StandardMaterial3D.new()
			tyre.albedo_color = Color("505253")
			tyre.albedo_texture = preload("../art/vehicles/KX81-Wheels_factory_rubber.png")
			tyre.normal_enabled = true
			tyre.normal_texture = preload("../art/vehicles/KX81-Wheels_factory_normal.png")
			tyre.normal_scale = 0.96
			tyre.roughness = 0.91
			tyre.metallic = 0.0
			part.material_override = tyre
		else:
			var nonmetal := "cardboard" in title or "carton" in title or "phenolic" in title or "paper" in title or "tape" in title or "hdpe" in title
			var wear := 0.26 if "machined" in title else 0.64
			if "rubber" in title: wear = 0.24
			if "paper" in title or "tape" in title: wear = 0.24
			# Smooth stamped / forged parts must not inherit the floor's
			# embossed diamond-plate pattern. Use the finer photographic
			# surface variation for patina, with restrained micro-normal.
			var mapped := _texture_material(0 if nonmetal else 3,material.roughness,material.metallic,wear,Vector2(2.2,2.2))
			mapped.set_shader_parameter("normal_strength",0.23 if nonmetal else 0.31)
			mapped.set_shader_parameter("brushed",0.18 if nonmetal else 0.82)
			mapped.set_shader_parameter("baked_visibility",true)
			mapped.set_shader_parameter("material_tint",material.albedo_color)
			part.material_override = mapped
	# Under-cabinet task lamp, memories of two runs, salvaged plates and
	# a January calendar clipped over the right-hand shelf edge.
	lights.box(Vector3(-4.73,2.23,-4.53),Vector3(2.68,0.035,0.085),Color("ffe1a9"))
	_print_at(Vector3(-4.75,2.495,-4.346),0.68,Rect2(648,360,376,108),0.022)
	_print_at(Vector3(-4.18,2.494,-4.345),0.36,Rect2(0,360,312,224),-0.084)
	_print_at(Vector3(-3.78,2.475,-4.344),0.33,Rect2(320,360,312,224),0.061)
	for x in [-4.18,-3.78]:
		paint.box(Vector3(x,2.604,-4.335),Vector3(0.115,0.036,0.007),Color("b1a27b"),Basis(Vector3.BACK,0.15))
	_print_at(Vector3(4.13,1.99,-3.777),0.52,Rect2(0,592,304,432),-0.045)
	metal.box(Vector3(4.14,2.33,-3.766),Vector3(0.13,0.068,0.03),STEEL)
	_print_at(Vector3(5.31,2.29,-3.798),0.69,Rect2(648,476,376,108),-0.037)
	_print_at(Vector3(7.60,1.965,-5.31),1.03,Rect2(320,592,348,432),0.014)
	_print_at(Vector3(-7.54,1.964,-5.31),1.01,Rect2(676,592,348,432),-0.03)
	var extinguisher := Vector3(6.62,0.91,-4.88)
	paint.cylinder(extinguisher,Vector3.UP,0.50,0.11,0.11,RED,18)
	paint.cylinder(extinguisher+Vector3.UP*0.283,Vector3.UP,0.07,0.11,0.063,RED,18)
	metal.cylinder(extinguisher+Vector3.UP*0.328,Vector3.UP,0.045,0.052,0.052,CHROME,10)
	chrome.box(extinguisher+Vector3(0,0.38,0.0),Vector3(0.19,0.034,0.057),CHROME)
	rubber.beam(extinguisher+Vector3(0.075,0.32,0),extinguisher+Vector3(0.20,0.09,0.04),0.026,0.026,RUBBER)
	paint.box(extinguisher+Vector3.BACK*0.113,Vector3(0.145,0.19,0.012),IVORY)


func _service_equipment() -> void:
	# Horizontal compressed-air tank with real end caps, motor, gauges and hose.
	var air := Vector3(-7.16,0.53,-3.85)
	var enamel := Color("52656a")
	paint.cylinder(air,Vector3.RIGHT,0.92,0.32,0.32,enamel,24,false)
	for s in [-1.0,1.0]:
		# Shallow spun-steel end caps share rings with the shell. Open
		# sections avoid coplanar discs and preserve the smooth silhouette.
		var axis: Vector3 = Vector3.RIGHT*s
		var profile := [Vector2(0.46,0.32),Vector2(0.52,0.304),
			Vector2(0.578,0.25),Vector2(0.62,0.154),Vector2(0.64,0.0)]
		for j in range(1,profile.size()):
			var a: Vector2 = profile[j-1]
			var b: Vector2 = profile[j]
			paint.cylinder(air+axis*((a.x+b.x)*0.5),axis,b.x-a.x,a.y,b.y,enamel,24,false)
		metal.cylinder(air+axis*0.45,axis,0.019,0.324,0.324,STEEL,24,false)
		chrome.cylinder(air+axis*0.643,axis,0.033,0.037,0.037,CHROME,6)
		rubber.cylinder(air+Vector3(s*0.34,-0.33,0.28),Vector3.BACK,0.10,0.15,0.15,RUBBER,18)
		metal.box(air+Vector3(s*0.31,-0.43,-0.20),Vector3(0.15,0.19,0.16),STEEL)
	metal.box(air+Vector3.UP*0.33,Vector3(0.56,0.085,0.40),CHARCOAL)
	metal.cylinder(air+Vector3(-0.16,0.47,0),Vector3.RIGHT,0.27,0.145,0.145,STEEL,18)
	for j in 5:
		metal.cylinder(air+Vector3(-0.26+j*0.05,0.47,0),Vector3.RIGHT,0.014,0.162,0.162,CHROME,18)
	metal.cylinder(air+Vector3(0.18,0.56,0),Vector3.UP,0.22,0.105,0.105,STEEL,16)
	chrome.cylinder(air+Vector3(0.31,0.66,0.13),Vector3.BACK,0.044,0.074,0.074,CHROME,16)
	paint.cylinder(air+Vector3(0.31,0.66,0.157),Vector3.BACK,0.012,0.058,0.058,IVORY,16)
	for j in 9:
		var angle := -0.56+j*0.53
		var tick := Vector3(cos(angle),sin(angle),0)
		var centre := air+Vector3(0.31,0.66,0.166)
		dark.beam(centre+tick*0.038,centre+tick*0.052,0.004,0.004,RED if j<=1 else BLACK)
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
		for dy in [-0.435,-0.175,0.175,0.435]:
			var band: Vector3 = p+Vector3.UP*dy
			metal.cylinder(band,Vector3.UP,0.018,0.258,0.258,STEEL,24,false)
			for side in [-1.0,1.0]:
				metal.cylinder(band+Vector3.UP*side*0.014,Vector3.UP*side,0.010,0.258,0.249,STEEL,24,false)
		chrome.cylinder(p+Vector3(0.095,0.46,0),Vector3.UP,0.041,0.044,0.044,CHROME,10)
		var label := p+Vector3(0,0.022*i,0.254)
		paint.box(label,Vector3(0.20,0.16,0.009),IVORY)
		paint.box(label+Vector3(0,0.048,0.006),Vector3(0.18,0.035,0.004),RED if i==0 else GOLD)
		for row in 3:
			dark.box(label+Vector3(-0.021,0.008-row*0.019,0.006),Vector3(0.116,0.006,0.004),CHARCOAL)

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
