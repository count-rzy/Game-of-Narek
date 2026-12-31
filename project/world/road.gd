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
	var gradient := ProceduralSkyMaterial.new()
	gradient.sky_top_color = Color("175888")
	gradient.sky_horizon_color = Color("f1c893")
	gradient.sky_curve = 0.098
	gradient.ground_horizon_color = gradient.sky_horizon_color
	gradient.ground_bottom_color = Color("947459")
	gradient.sun_angle_max = 6.0
	sky.sky_material = gradient
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.53
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.99
	env.fog_enabled = true
	env.fog_light_color = Color("f4d2b8")
	env.fog_light_energy = 0.76
	env.fog_density = 0.0038
	env.fog_sky_affect = 0.14
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffdeb0")
	sun.light_energy = 1.42
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 78.0
	sun.rotation_degrees = Vector3(-27,-52,0)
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
		for j in range(-12,13):
			var peak := Vector3(40*j,rng.randf_range(30,92)+layer*34,-620-layer*90)
			if j>-12:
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
			if (variant+side+2)%5<2:
				if d%4==0:
					deco.box(a+x*6.48+Vector3.UP*0.32,Vector3(0.13,0.68,0.15),STEEL)
				for y: float in [0.46,0.62]:
					var off := x*6.4+Vector3.UP*y
					deco.beam(a+off,b+off,0.105,0.16,STEEL)
			if d%4!=0:
				continue
			var count := 1 if dry and side==1 else 4
			for k in count:
				var p := a+x*rng.randf_range(9.3,48)+Vector3.FORWARD*rng.randf_range(0,4)
				var h := rng.randf_range(4.7,16.0)
				_pine(trees,distant,p,h,dry and k==0)
			if variant in [0,3,6] and side==-1:
				var rock := a+x*rng.randf_range(15,25)
				var size := rng.randf_range(4,9)
				terrain.cylinder(rock+Vector3.UP*size*0.35,Vector3.UP,size,size*0.94,size*0.54,Color("675f58"),6)
			_grass(terrain,a,x)
	_pole(deco,Vector3.ZERO)
	# A pole at the midpoint keeps the wire inside this template.
	_pole(deco,Vector3(0,0,-50))
	var sign_pos := Vector3(6.9,1.65,0)
	deco.box(sign_pos-Vector3(0,1.05,0.065),Vector3(0.081,1.4,0.08),STEEL)
	deco.box(sign_pos,Vector3(1.75,0.82,0.075),Color("235962"))
	return [road.to_mesh(),deco.to_mesh(),terrain.to_mesh(),trees.to_mesh(),distant.to_mesh()]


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
	for k in 9:
		var p := a+x*rng.randf_range(6.25,14.0)+Vector3.FORWARD*rng.randf_range(0,4)
		var h := rng.randf_range(0.12,0.55)
		var green := Color("776c36").lerp(Color("d2ab63"),rng.randf())
		for blade in 4:
			var foot := p+Vector3.RIGHT*(blade-1.5)*h*0.3
			var tip := foot+Vector3((blade-1.5)*0.28,rng.randf_range(0.6,1.2),rng.randf_range(-0.4,0.4))*h
			terrain.face(foot,foot+Vector3.RIGHT*h*0.26,tip,tip,green)


func _strip(m: RefCounted, a: Vector3, b: Vector3, x: float, width: float, c: Color, y := 0.009) -> void:
	var l := Vector3(x-width*0.5,y,0)
	var r := Vector3(x+width*0.5,y,0)
	m.face(a+l,a+r,b+r,b+l,c)


func _pine(m: RefCounted, far: RefCounted, p: Vector3, h: float, amber: bool) -> void:
	m.cylinder(p+Vector3.UP*h*0.34,Vector3.UP,h*0.72,h*0.023,h*0.009,Color("503d30"),5,false)
	var base := Color("092b2e").lerp(Color("355438"),rng.randf())
	var width := rng.randf_range(0.103,0.226)*h
	if amber:
		base = Color("9e5421").lerp(Color("d99232"),rng.randf())
	far.cylinder(p+Vector3.UP*h*0.52,Vector3.UP,h*0.96,width,0.01,base,5,false)
	for i in 5:
		var pos := p+Vector3.UP*h*(0.30+i*0.128)
		var radius := width*(1.0-i*0.153)
		var top := pos+Vector3.UP*h*(0.18 if i==4 else 0.245)
		var previous := pos+Vector3.RIGHT*radius
		for j in range(1,11):
			var next := pos+Vector3.RIGHT.rotated(Vector3.UP,TAU*j/10)*radius*(0.69 if j%2 else 1.0)
			next.y += sin(j*5.0)*0.038*h if j<10 else 0.0
			m.face(previous,top,next,previous,base.lightened(i*0.022))
			previous = next
