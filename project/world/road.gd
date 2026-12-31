extends Node3D

const Batch = preload("../art/mesh_builder.gd")
const LENGTH := 1200.0
const WIDTH := 5.25
const EDGE := 5.68
const LINE := Color("efe8cd")
const STEEL := Color("969692")
var rng := RandomNumberGenerator.new()
var scenery := Batch.paint()
var asphalt := ShaderMaterial.new()


static func centre(d: float) -> float:
	# Begin with a clear straight, then two gradual S bends.
	var t := clampf(d-140.0,0.0,960.0)
	return (1.0-cos(t*TAU/480.0))*12.0


func _ready() -> void:
	rng.seed = 1709
	asphalt.shader = preload("asphalt.gdshader")
	_sky()
	_ridges()
	for i in range(-1,14):
		_sector(i*100)
	_finish()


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
			for j in range(-4,57):
				var z := j*-35.0
				var base := Vector3(side*32, -3,z)
				var crest := Vector3(side*(90+layer*95+rng.randf_range(-12,12)),rng.randf_range(12,32)+layer*37,z)
				if j>-4:
					var c := Color("646954") if layer==0 else Color("636473")
					m.face(a,base,crest,b,c)
				a=base
				b=crest
	for layer in 3:
		var old := Vector3.ZERO
		for j in range(-12,13):
			var peak := Vector3(40*j,rng.randf_range(30,92)+layer*34,-1420-layer*95)
			if j>-12:
				m.face(Vector3(old.x,-3,old.z),Vector3(peak.x,-3,peak.z),peak,old,Color("596574"))
			old=peak
	m.bake(self,"Highlands",scenery,false)


func _sector(start: int) -> void:
	var road := Batch.new()
	var deco := Batch.new()
	var trees := Batch.new()
	var terrain := Batch.new()
	for d in range(start,start+100,4):
		var a := Vector3(centre(d),0,-d)
		var b := Vector3(centre(d+4),0,-d-4)
		var w := Vector3.RIGHT * WIDTH
		road.face(a-w,a+w,b+w,b-w,Color.WHITE)
		if d%12==0:
			_strip(deco,a,b,0,0.15,LINE)
		for side in [-1,1]:
			_strip(deco,a,b,side*4.88,0.128,LINE)
			_strip(deco,a,b,side*5.56,0.65,Color("a28e75"),-0.012)
			var x := Vector3.RIGHT*float(side)
			terrain.face(a+x*5.6-Vector3.UP*0.05,a+x*82-Vector3.UP*0.05,b+x*82-Vector3.UP*0.05,b+x*5.6-Vector3.UP*0.05,Color("918453"))
			if d%12==0:
				var post := a+x*6.12
				deco.box(post+Vector3.UP*0.48,Vector3(0.14,0.96,0.14),LINE)
				deco.box(post+Vector3.UP*0.79,Vector3(0.15,0.21,0.15),Color("222528"))
				deco.box(post+Vector3(0,0.79,0.08),Vector3(0.103,0.11,0.02),Color("f88921"))
			if (d+160*side+360)%360 < 148:
				deco.box(a+x*6.48+Vector3.UP*0.32,Vector3(0.13,0.68,0.15),STEEL)
				for y in [0.46,0.62]:
					var off := x*6.4+Vector3.UP*float(y)
					deco.beam(a+off,b+off,0.105,0.16,STEEL)
			for k in 3:
				var p := a+x*rng.randf_range(8.4,49)+Vector3.FORWARD*rng.randf_range(0,4)
				_pine(trees,p,rng.randf_range(4.7,16.0))
			for k in 9:
				var p := a+x*rng.randf_range(6.25,14.0)+Vector3.FORWARD*rng.randf_range(0,4)
				var h := rng.randf_range(0.12,0.55)
				var green := Color("776c36").lerp(Color("d2ab63"),rng.randf())
				for blade in 4:
					var foot := p+Vector3.RIGHT*(blade-1.5)*h*0.3
					var tip := foot+Vector3((blade-1.5)*0.28,rng.randf_range(0.6,1.2),rng.randf_range(-0.4,0.4))*h
					terrain.face(foot,foot+Vector3.RIGHT*h*0.26,tip,tip,green)
			if d%40==0 and side==-1:
				var p := a+x*8.25
				deco.box(p+Vector3.UP*3.35,Vector3(0.19,6.7,0.19),Color("534334"))
				deco.box(p+Vector3.UP*6.3,Vector3(2.7,0.14,0.15),Color("554232"))
				for dx in [-1,1]:
					var v := p+Vector3(dx,6.46,0)
					var end := Vector3(centre(d+40)-8.25+dx,6.46,-d-40)
					var mid := v.lerp(end,0.5)-Vector3.UP*0.83
					deco.beam(v,mid,0.031,0.031,Color("262327"))
					deco.beam(mid,end,0.031,0.031,Color("262327"))
		if d>0 and d%100==0:
			var sign_pos := a+Vector3(6.9,1.65,0)
			deco.box(sign_pos-Vector3.UP,Vector3(0.081,2,0.08),STEEL)
			deco.box(sign_pos,Vector3(1.75,0.82,0.075),Color("235962"))
			var label := Label3D.new()
			label.position = sign_pos+Vector3.BACK*0.05
			label.pixel_size = 0.009
			label.font_size = 56
			label.text = "%d м" % d
			label.outline_size = 0
			label.visibility_range_end = 85
			add_child(label)
	for instance in [road.bake(self,"Asphalt",asphalt,false),deco.bake(self,"Markings",scenery),terrain.bake(self,"Verge",scenery,false),trees.bake(self,"Pines",scenery)]:
		instance.visibility_range_end = 470.0 if instance.name.begins_with("Pines") else 690.0


func _strip(m: RefCounted, a: Vector3, b: Vector3, x: float, width: float, c: Color, y := 0.009) -> void:
	var l := Vector3(x-width*0.5,y,0)
	var r := Vector3(x+width*0.5,y,0)
	m.face(a+l,a+r,b+r,b+l,c)


func _pine(m: RefCounted, p: Vector3, h: float) -> void:
	m.cylinder(p+Vector3.UP*h*0.34,Vector3.UP,h*0.72,h*0.023,h*0.009,Color("503d30"),5,false)
	var base := Color("092b2e").lerp(Color("355438"),rng.randf())
	var width := rng.randf_range(0.103,0.226)*h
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


func _finish() -> void:
	var m := Batch.new()
	for side in [-1,1]:
		m.box(Vector3(side*5.65,2.55,-LENGTH),Vector3(0.18,5.1,0.18),STEEL)
	for i in range(-12,12):
		for j in 2:
			var c := LINE if (i+j)%2==0 else Color("161b1e")
			m.box(Vector3((i+0.5)*0.48,4.49+j*0.48,-LENGTH),Vector3(0.48,0.48,0.14),c)
	m.bake(self,"Finish gate",scenery)
