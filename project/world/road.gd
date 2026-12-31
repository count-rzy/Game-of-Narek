extends Node3D

const Batch = preload("../art/mesh_builder.gd")
const Profile = preload("profile.gd")
const Sector = preload("sector.gd")
const POOL_SIZE := 10
const VARIANTS := 7
const LINE := Color("efe8cd")
const STEEL := Color("969692")
var rng := RandomNumberGenerator.new()
var templates := []
var slots: Array[Sector] = []
var origin := -9999
var skyline: MeshInstance3D


func _ready() -> void:
	rng.seed = 1709
	_sky()
	_ridges()
	for variant in VARIANTS:
		templates.append(_template(variant))
	for i in POOL_SIZE:
		var slot := Sector.new()
		add_child(slot)
		slots.append(slot)
	follow(0.0)


func follow(distance: float) -> float:
	# One behind, the current span and eight ahead. Move the reference frame
	# at the same instant as the car and camera to keep coordinates small.
	var current := Profile.sector(distance)
	if current != origin:
		origin = current
		for i in range(current-1,current+POOL_SIZE-1):
			var slot := slots[posmod(i,POOL_SIZE)]
			if slot.index!=i:
				var variant := posmod(hash(Vector2i(i,721)),VARIANTS)
				slot.assign(i,templates[variant])
			slot.position.z = (current-i)*Profile.SPAN
	var local_z := origin*Profile.SPAN-distance
	skyline.position.z = local_z
	return local_z


func _sky() -> void:
	var sky := Sky.new()
	var gradient := ShaderMaterial.new()
	gradient.shader = preload("alpine.gdshader")
	var noise := FastNoiseLite.new()
	noise.seed = 2908
	noise.frequency = 0.037
	noise.fractal_octaves = 5
	var clouds := noise.get_seamless_image(256,256)
	clouds.generate_mipmaps()
	gradient.set_shader_parameter("noise_map",ImageTexture.create_from_image(clouds))
	sky.sky_material = gradient
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.71
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.99
	env.fog_enabled = true
	env.fog_light_color = Color("b9bfce")
	env.fog_light_energy = 0.57
	env.fog_sun_scatter = 0.072
	env.fog_density = 0.0031
	env.fog_sky_affect = 0.02
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffcf98")
	sun.light_energy = 2.42
	sun.light_angular_distance = 0.48
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 94.0
	sun.rotation_degrees = Vector3(-17,-151,0)
	add_child(sun)


func _ridges() -> void:
	var m := Batch.new()
	for side in [-1,1]:
		for layer in 2:
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			for j in range(-6,28):
				var z := j*-35.0
				var base := Vector3(side*32, -3,z)
				var crest := Vector3(side*(90+layer*95+rng.randf_range(-12,12)),rng.randf_range(12,32)+layer*37,z)
				if j>-6:
					var c := Color("646954") if layer==0 else Color("636473")
					m.face(a,base,crest,b,c)
				a=base
				b=crest
	for layer in 3:
		var old := Vector3.ZERO
		for j in range(-96,97):
			var elevation := 46.0+sin(j*0.17+layer*3.0)*16.0+sin(j*0.54)*4.1
			var detail := sin(float(j*73+layer*61))*3.9
			var peak := Vector3(5*j,elevation+detail+layer*38.0,-620-layer*90)
			if j>-96:
				m.face(Vector3(old.x,-3,old.z),Vector3(peak.x,-3,peak.z),peak,old,Color("596574"))
			old=peak
	skyline = m.bake(self,"Highlands",Batch.paint(),false)


func _template(variant: int) -> Array:
	var road := Batch.new()
	var deco := Batch.new()
	var trees := Batch.new()
	var distant := Batch.new()
	var terrain := Batch.new()
	var w := Vector3.RIGHT*Profile.WIDTH
	var dry := variant in [2,5]
	var verge := Color("a58751") if dry else Color("7b8148")
	verge.a = 0.5
	for d in range(0,Profile.SPAN,Profile.STEP):
		var a := Vector3(0,0,-d)
		var b := Vector3(0,0,-d-Profile.STEP)
		road.face(a-w,a+w,b+w,b-w,Color.WHITE)
		if d%10<4:
			_strip(deco,a,b,0,0.15,LINE)
		for side: int in [-1,1]:
			_strip(deco,a,b,side*4.88,0.128,LINE)
			_strip(deco,a,b,side*5.56,0.65,Color("a28e75"),-0.012)
			var x := Vector3.RIGHT*side
			terrain.face(a+x*5.6-Vector3.UP*0.05,a+x*82-Vector3.UP*0.05,b+x*82-Vector3.UP*0.05,b+x*5.6-Vector3.UP*0.05,verge)
			if d%10==0:
				var post := a+x*6.12
				deco.box(post+Vector3.UP*0.48,Vector3(0.14,0.96,0.14),LINE)
				deco.box(post+Vector3.UP*0.79,Vector3(0.15,0.21,0.15),Color("222528"))
				deco.box(post+Vector3(0,0.79,0.08),Vector3(0.103,0.11,0.02),Color("f88921"))
			if d%4==0:
				deco.box(a+x*5.83+Vector3.UP*0.32,Vector3(0.13,0.68,0.15),STEEL)
				deco.box(a+x*5.635+Vector3.UP*0.54,Vector3(0.026,0.316,0.075),Color("68696a"))
				for y: float in [0.46,0.62]:
					deco.cylinder(a+x*5.611+Vector3.UP*y,x,0.028,0.027,0.027,Color("c1c1b7"),6)
			for y: float in [0.46,0.62]:
				var off := x*5.74+Vector3.UP*y
				deco.beam(a+off,b+off,0.105,0.16,STEEL if y>0.5 else Color("676761"))
			if d%10==0:
				deco.box(a+x*5.67+Vector3.UP*0.62,Vector3(0.051,0.125,0.23),Color("ff8b25"))
			if d%4!=0:
				continue
			var count := 2 if dry and side==1 else 4
			for k in count:
				var p := a+x*rng.randf_range(9.8,37)+Vector3.FORWARD*rng.randf_range(0,4)
				var h := rng.randf_range(7.8,20.0)
				_pine(trees,distant,p,h,dry and k==0)
			if variant in [0,3,6] and side==-1:
				var rock := a+x*rng.randf_range(15,25)
				var size := rng.randf_range(4,9)
				_boulder(terrain,rock,size)
			_grass(terrain,a,x)
			_understory(trees,distant,a,x,d,variant)
	_pole(deco,Vector3.ZERO)
	# A pole at the midpoint keeps the wire inside this template.
	_pole(deco,Vector3(0,0,-50))
	var sign_pos := Vector3(6.9,1.65,0)
	deco.box(sign_pos-Vector3(0,1.05,0.065),Vector3(0.081,1.4,0.08),STEEL)
	deco.box(sign_pos,Vector3(1.75,0.82,0.075),Color("235962"))
	return [road.to_mesh(),deco.to_mesh(),terrain.to_mesh(),trees.to_mesh(),distant.to_mesh()]


func _understory(near_trees: RefCounted, far_trees: RefCounted, a: Vector3, x: Vector3, d: int, variant: int) -> void:
	# Independent placement keeps the stage 04 forest and markers in place.
	var seed_value := posmod(hash(Vector3i(variant,d,int(x.x))),1000)
	var f := seed_value*0.001
	var h := 9.0+11.0*f
	var at := a+x*(34.0+f*12.0)-Vector3.UP*0.12
	var axis := Vector3.RIGHT*(h*0.29)
	var tint := Color("859d9d")
	_foliage(near_trees,at,h,axis,f>0.5,tint)
	_foliage(far_trees,at,h,axis,f>0.5,tint)
	if f<0.34:
		return
	for k in 3:
		var p := a+x*(7.45+f*4.2+k*0.73)-Vector3.FORWARD*k
		var small := 0.8+f*(1.3+k*0.41)
		var needles := Color("beb449") if seed_value%5==1 else Color("8b9968")
		_foliage(near_trees,p,small,Vector3.RIGHT*small*0.39,false,needles)
		_foliage(near_trees,p,small,Vector3.BACK*small*0.39,false,needles)


func _pole(m: RefCounted, a: Vector3) -> void:
	var p := a+Vector3.LEFT*8.25
	m.box(p+Vector3.UP*3.35,Vector3(0.19,6.7,0.19),Color("534334"))
	m.box(p+Vector3.UP*6.3,Vector3(2.7,0.14,0.15),Color("554232"))
	for dx in [-1,1]:
		var v := p+Vector3(dx,6.46,0)
		var end := v+Vector3.FORWARD*50
		var mid := v.lerp(end,0.5)-Vector3.UP*0.86
		m.beam(v,mid,0.031,0.031,Color("262327"))
		m.beam(mid,end,0.031,0.031,Color("262327"))


func _grass(terrain: RefCounted, a: Vector3, x: Vector3) -> void:
	for k in 17:
		var p := a+x*rng.randf_range(6.25,14.0)+Vector3.FORWARD*rng.randf_range(0,4)
		var h := rng.randf_range(0.12,0.55)
		var green := Color("534f20").lerp(Color("ceb26d"),rng.randf())
		for blade in 4:
			var foot := p+Vector3.RIGHT*(blade-1.5)*h*0.3
			var tip := foot+Vector3((blade-1.5)*0.28,rng.randf_range(0.6,1.2),rng.randf_range(-0.4,0.4))*h
			terrain.face(foot,foot+Vector3.RIGHT*h*0.113,tip,tip,green)


func _strip(m: RefCounted, a: Vector3, b: Vector3, x: float, width: float, c: Color, y := 0.009) -> void:
	var l := Vector3(x-width*0.5,y,0)
	var r := Vector3(x+width*0.5,y,0)
	m.face(a+l,a+r,b+r,b+l,c)


func _boulder(m: RefCounted, p: Vector3, scale_m: float) -> void:
	var rings := []
	for tier in 3:
		var points := PackedVector3Array()
		for j in 8:
			var r := scale_m*(1.0-0.29*tier)*rng.randf_range(0.78,1.13)
			var point := p+Vector3.RIGHT.rotated(Vector3.UP,TAU*j/8.0)*r
			point.y = scale_m*(tier*0.47+rng.randf_range(-0.24,-0.02))
			points.append(point)
		rings.append(points)
	var rock := Color(0.4,0.36,0.31,0.05)
	for j in 8:
		var k := (j+1)%8
		for row in 2:
			m.face(rings[row][j],rings[row+1][j],rings[row+1][k],rings[row][k],rock)
		m.face(rings[2][j],rings[2][k],p+Vector3.UP*scale_m,rings[2][j],rock)


func _pine(m: RefCounted, far: RefCounted, p: Vector3, h: float, amber: bool) -> void:
	var tint := Color(0.67,0.89,0.82) if not amber else Color(1.0,0.61,0.22)
	var width := h*rng.randf_range(0.185,0.265)
	var first := rng.randf()<0.5
	p.y = -0.16
	var tilt := rng.randf_range(-0.38,0.38)
	var axis := Vector3.RIGHT.rotated(Vector3.UP,tilt)*width
	_foliage(m,p,h,axis,first,tint)
	_foliage(m,p,h,axis.rotated(Vector3.UP,PI*0.5),first,tint)
	_foliage(far,p,h,axis,first,tint)


func _foliage(m: RefCounted, p: Vector3, h: float, axis: Vector3, first: bool, tint: Color) -> void:
	var u := 0.002 if first else 0.502
	m.face(p-axis,p+axis,p+axis+Vector3.UP*h,p-axis+Vector3.UP*h,tint)
	m.uvs.append_array([Vector2(u,1),Vector2(u+0.496,1),Vector2(u+0.496,0),Vector2(u,0)])
