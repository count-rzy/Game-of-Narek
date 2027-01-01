extends RefCounted
## Snowbound pass. All local details are baked once into the standard sector batches.
const Conifer = preload("conifer.gd")
const RockScan = preload("rock_scan.gd")
const Profile = preload("profile.gd")
const SNOW := Color(0.91,0.95,1.0,0.5)
const ROCK := Color(0.30,0.34,0.42,0.05)
const RED := Color("d82d20")
const WHITE := Color("f6f9ff")
const STEEL := Color("596675")
const BANK_WIDTH := 20
# Each summit gives an azimuth, apparent height and slope of its shoulders.
const RANGES := [
	[Vector3(-0.50,0.28,0.63),Vector3(-0.21,0.26,0.81),Vector3(0.05,0.22,0.71),
		Vector3(0.255,0.275,0.84),Vector3(0.385,0.334,0.78),Vector3(0.50,0.277,0.68)],
	[Vector3(-0.65,0.22,0.45),Vector3(-0.454,0.256,0.75),Vector3(-0.33,0.31,0.88),
		Vector3(-0.136,0.191,0.6),Vector3(0.24,0.15,0.55),Vector3(0.60,0.268,0.42)]
]
var rng := RandomNumberGenerator.new()


func populate(deco: RefCounted, terrain: RefCounted, trees: RefCounted, distant: RefCounted, variant: int) -> void:
	rng.seed = 14861 + variant*997
	for side: int in [-1,1]:
		var start: int = terrain.verts.size()
		_banks(terrain,side,variant)
		var lodges := []
		if variant==0:
			lodges = [21.0,48.0] if side<0 else [39.0]
		elif variant==3:
			lodges = [77.0] if side<0 else [26.0,92.0]
		elif variant==4:
			lodges = [14.0,32.0,55.0] if side>0 else [58.0,84.0]
		for d: float in lodges:
			var at := Vector3(side*rng.randf_range(14.3,16.5),0,-d)
			var begin: int=deco.verts.size()
			var style := rng.randi_range(0,2)
			_chalet(deco,at,side,style)
			var size := Vector3(rng.randf_range(0.82,1.13),rng.randf_range(0.76,1.0),rng.randf_range(0.80,1.13))
			var rotation := Basis(Vector3.UP,rng.randf_range(-0.13,0.13))
			for i in range(begin,deco.verts.size()):
				deco.verts[i]=at+rotation*((deco.verts[i]-at)*size)
				deco.normals[i]=(rotation*(deco.normals[i]/size)).normalized()
			_contact(terrain,start,at,7.7)
		if not lodges.is_empty():
			_fence(deco,side,lodges.front()-8.0,lodges.back()+7.0)
		for d in range(5,Profile.SPAN,20):
			var foot := Vector3(6.14*side,0,-d)
			for stripe in 5:
				deco.box(foot+Vector3.UP*(0.32+stripe*0.33),Vector3(0.097,0.33,0.097),RED if stripe%2==0 else WHITE)
			deco.box(foot+Vector3.UP*1.84,Vector3(0.123,0.08,0.123),WHITE)

		# A few open meadows let the peaks show between the wooded stretches.
		var cliff := _is_cut(side,variant)
		if cliff:
			for d in range(10,93,7):
				var size := rng.randf_range(4.0,8.5)
				var height := rng.randf_range(7.0,16.0)
				var foot_d := float(d)
				var x := 12.0+0.35*size
				_crag(terrain,Vector3(side*x,_cut_height(x,foot_d,side,variant)-0.5,-foot_d),size*0.38,height*0.21)
				for k in 3:
					var r := rng.randf_range(1.2,3.7)
					var foot := Vector3(side*(8.8+r),-0.35,-d+k*1.9)
					_crag(terrain,foot,r,r*rng.randf_range(0.68,1.85))
					_contact(terrain,start,foot,r+2.3)
		for d in range(3,99,4):
			if variant==3 and absf(d-56)<9.0:
				continue
			var clearing := variant==0 or (variant==4 and side>0)
			for k in 3:
				var x := rng.randf_range(25.0,51.0)
				var h := rng.randf_range(9.5,20.0)
				if clearing:
					h *= 0.73
				_fir(trees,distant,Vector3(x*side,-0.22,-d+rng.randf_range(-2,2)),h)
			var occupied := false
			for cabin in lodges:
				if d>=cabin-12.0 and d<cabin+7.0:
					occupied = true
			if occupied:
				continue
			if not cliff and (not clearing or d<19 or d in [35,59,91]):
				var x := rng.randf_range(11,20)
				var h := rng.randf_range(6.0,14.0) if d<19 or not clearing else rng.randf_range(3.5,7.0)
				var at := Vector3(x*side,-0.18,-d)
				_fir(trees,distant,at,h)
				_contact(terrain,start,at,2.0+h*0.20)
			if rng.randf()<0.53:
				var foot := Vector3(side*rng.randf_range(8.7,10.4),-0.12,-d)
				if rng.randf()<0.32:
					_crag(terrain,foot,rng.randf_range(0.47,1.4),rng.randf_range(0.6,1.5))
				else:
					_fir(trees,distant,foot,rng.randf_range(1.1,3.6))
				_contact(terrain,start,foot,2.4)
	if variant==3:
		_cableway(deco)


func _is_cut(side: int, variant: int) -> bool:
	return (side<0 and variant in [1,5]) or (side>0 and variant in [2,6])


func _cut_height(x: float,d: float,side: int,variant: int) -> float:
	if not _is_cut(side,variant): return 0.0
	var fade := smoothstep(0.0,14.0,minf(d,Profile.SPAN-d))
	var offset := 0.57*sin(d*0.32+variant)+0.29*cos(d*0.93+side)
	var terrace := smoothstep(11.5+offset,14.8+offset,x)*2.8+smoothstep(15.9+offset,18.8+offset,x)*4.2
	var talus := 0.64*sin(d*0.61+x*1.12)+0.33*sin(d*1.41-x*1.64)
	var edge := smoothstep(10.5,13.5,x)*(1.0-smoothstep(23.0,29.0,x))
	return fade*(terrace*(1.0-smoothstep(20.0,29.0,x))+talus*edge)


func _banks(m: RefCounted, side: int, variant: int) -> void:
	# Taper variations out at both ends so any two variants share an exact seam.
	var rows: Array[PackedVector3Array] = []
	for d in range(0,Profile.SPAN+1,Profile.STEP):
		var fade := clampf(minf(d,Profile.SPAN-d)/7.0,0.0,1.0)
		var h := 0.75 + fade*(0.26*sin(d*0.29+side+variant)+rng.randf_range(-0.11,0.11))
		var w := fade*rng.randf_range(-0.21,0.32)
		var row := PackedVector3Array([
			Vector3(5.60*side,-0.05,-d),Vector3(5.85*side,0.015,-d),
			Vector3((6.06+w*0.41)*side,h*0.42,-d),Vector3((6.37+w)*side,h*0.87,-d),
			Vector3((6.96+w)*side,h,-d),Vector3((7.65+w)*side,h*0.81,-d),
			Vector3(8.6*side,h*0.37,-d)
		])
		for x: float in [9.55,10.7,12,14,16,18,20,23,28,34,42,55,82]:
			var rise := 0.11+fade*(0.16*sin(d*0.26+x*0.57)+0.08*cos(d*0.5-x*0.81))
			row.append(Vector3(x*side,rise+_cut_height(x,d,side,variant),-d))
		rows.append(row)
	var start: int=m.verts.size()
	_surface(m,rows,SNOW,side>0)
	if _is_cut(side,variant):
		for i in range(start,m.verts.size()):
			var pos: Vector3=m.verts[i]
			var n: Vector3=m.normals[i]
			if absf(pos.x)>11.2 and absf(pos.x)<28.0 and pos.y>0.7 and absf(n.y)<0.79:
				m.colours[i]=ROCK


func _contact(m: RefCounted, start: int, p: Vector3, radius: float) -> void:
	# Bake occlusion at the bases into the ground, without transparent decals.
	var first := maxi(1,floori((-p.z-radius)/Profile.STEP))
	var end := mini(Profile.SPAN/Profile.STEP,ceili((-p.z+radius)/Profile.STEP))
	for row in range(first,end):
		for j in range(5,BANK_WIDTH-4):
			var id := start+row*BANK_WIDTH+j
			var shade := 0.58+0.42*smoothstep(0.0,radius,p.distance_to(m.verts[id]))
			var tint: Color = m.colours[id]
			if tint.a>0.35 and tint.r>SNOW.r*shade:
				m.colours[id] = Color(SNOW.r*shade,SNOW.g*shade,SNOW.b*shade,0.5)


func _fir(near_trees: RefCounted, far_trees: RefCounted, p: Vector3, h: float) -> void:
	var axis := Vector3.RIGHT.rotated(Vector3.UP,rng.randf_range(-0.39,0.39))*h*rng.randf_range(0.28,0.39)
	var tint := Color("77959e").lerp(Color("e8f6ff"),rng.randf())
	var u := 0.002 if rng.randf()<0.5 else 0.502
	if absf(p.x)<23.0 and h>3.8:
		Conifer.grow(near_trees,p,h,true,hash(p))
	for i in 3:
		if i<2 and absf(p.x)<23.0 and h>3.8: continue
		var batch := far_trees if i==2 else near_trees
		var x := axis.rotated(Vector3.UP,PI*0.5) if i==1 else axis
		batch.face(p-x,p+x,p+x+Vector3.UP*h,p-x+Vector3.UP*h,tint)
		batch.uvs.append_array([Vector2(u,0.93),Vector2(u+0.496,0.93),Vector2(u+0.496,0),Vector2(u,0)])


func _crag(m: RefCounted, p: Vector3, radius: float, h: float) -> void:
	if radius<1.3:
		RockScan.append(m,p,radius,h,hash(p),ROCK)
		return
	# Broken angular stone slabs, snow accumulation from the terrain shader.
	var rand := RandomNumberGenerator.new()
	rand.seed=hash(p)
	var bands: Array[PackedVector3Array]=[]
	var phase := rand.randf()*TAU
	var tiers := [0.78,1.0,0.77,0.42]
	for j in 4:
		var ring := PackedVector3Array()
		var level: float=[0.0,0.21,0.68,1.0][j]
		for k in 7:
			var a := phase+TAU*k/7.0
			var r: float=radius*tiers[j]*(0.76+0.31*rand.randf())
			ring.append(p+Vector3(cos(a)*r+0.22*j*radius,h*level+rand.randf_range(-0.07,0.07)*h,sin(a)*r*0.76))
		bands.append(ring)
	for j in 3:
		for k in 7:
			var next := (k+1)%7
			m.face(bands[j][k],bands[j+1][k],bands[j+1][next],bands[j][next],ROCK)
	var tip := p+Vector3(radius*0.49,h*1.02,0)
	for k in 7:
		m.face(bands[3][k],tip,bands[3][(k+1)%7],bands[3][(k+1)%7],ROCK)


func _chalet(m: RefCounted, p: Vector3, side: int, style: int) -> void:
	var beam := Color("41251f",0.79)
	var boards: Color = [Color("8f5032",0.79),Color("693c2a",0.79),Color("ad663a",0.79)][style]
	var trim: Color = [Color("9d281a"),Color("275147"),Color("553029")][style]
	var ice := Color("cbdcea")
	m.box(p+Vector3.UP*1.19,Vector3(8.22,3.08,7.84),Color("c8bba7",0.90))
	m.box(p+Vector3.UP*4.0,Vector3(8.14,2.6,7.78),boards)
	# Individual staggered stone courses and chamfered timber corner joints.
	for face: Vector3 in [Vector3.BACK,Vector3.LEFT*side]:
		var across := Vector3.UP.cross(face)
		var wall := p+face*4.14
		var basis := Basis(across,Vector3.UP,face)
		for row in 4:
			for j in range(-5,6):
				var at: Vector3 = wall+across*(j*0.73+(0.34 if row%2 else 0))+Vector3.UP*(0.22+row*0.35)
				var stone := Color("8c857c",0.85).darkened(0.07*posmod(j+row,3))
				m.box(at,Vector3(0.69,0.31,0.16),stone,basis)
	for i in 12:
		var y := 2.82+0.206*i
		m.box(p+Vector3.UP*y,Vector3(8.23,0.035,7.84),boards.darkened(0.22))
		# Alternating projecting ends at the four corners break the cube silhouette.
		for dx: float in [-3.98,3.98]:
			for dz: float in [-3.77,3.77]:
				m.box(p+Vector3(dx,y,dz),Vector3(0.29,0.17,0.47) if i%2 else Vector3(0.47,0.17,0.29),boards.lightened(0.08))
	for dx in [-3.98,-1.14,1.14,3.98]:
		m.box(p+Vector3(dx,2.75,3.96),Vector3(0.19,5.15,0.18),beam)
	for dz in [-3.77,-1.15,1.15,3.77]:
		m.box(p+Vector3(-4.14*side,2.75,dz),Vector3(0.18,5.15,0.19),beam)

	for face: Vector3 in [Vector3.BACK,Vector3.LEFT*side]:
		var wall := p+face*(3.94 if face.z>0 else 4.14)
		var across := Vector3.UP.cross(face)
		for x in [-2.52,0,2.52]:
			_window(m,wall+Vector3.UP*4.02+across*x,face,trim)
			if x==0 and face.z>0:
				m.box(wall+Vector3.UP*1.29,Vector3(1.62,2.58,0.14),beam)
				m.box(wall+Vector3(0,1.78,0.08),Vector3(0.83,0.85,0.05),Color(1,0.61,0.22,0.25))
				m.box(wall+Vector3(0,0.2,0.39),Vector3(2.2,0.40,0.9),Color("5a4e4b",0.85))
			else:
				_window(m,wall+Vector3.UP*1.61+across*x,face,trim)
	m.box(p+Vector3(0,2.79,4.40),Vector3(8.84,0.25,1.34),beam)
	for j in range(-13,14):
		m.box(p+Vector3(j*0.32,3.34,4.94),Vector3(0.155,0.92,0.12),boards)
	m.box(p+Vector3(0,3.75,4.94),Vector3(8.72,0.12,0.16),beam)
	m.box(p+Vector3(0,3.85,4.94),Vector3(8.75,0.10,0.17),ice)
	for dz in [-3.88,3.88]:
		var centre := p+Vector3(0,5.28,dz)
		m.face(centre+Vector3.LEFT*4.1,centre+Vector3.RIGHT*4.1,centre+Vector3.UP*2.84,centre+Vector3.UP*2.84,boards)
	_window(m,p+Vector3(0,6.27,3.91),Vector3.BACK,trim)
	for dx: float in [-1,1]:
		var eave := p+Vector3(5.16*dx,4.73,0)
		var ridge := p+Vector3.UP*8.08
		# Thin roof, exposed rafters and a soft, irregular snow cap, not white planks.
		m.beam(eave,ridge,10.48,0.14,beam)
		for row in 12:
			var z0 := -5.24+10.48*row/12.0
			var z1 := -5.24+10.48*(row+1)/12.0
			var drift0 := 0.16+0.09*sin(row*1.7+style)
			var drift1 := 0.16+0.09*sin((row+1)*1.7+style)
			var a := ridge+Vector3(0,0.20,z0)
			var b := eave+Vector3(0,drift0,z0)
			var c := eave+Vector3(0,drift1,z1)
			var d := ridge+Vector3(0,0.20,z1)
			m.face(a,b,c,d,WHITE)
			m.face(b,eave+Vector3(0,0.035,z0),eave+Vector3(0,0.035,z1),c,ice)
			var rafter := Vector3.BACK*(z0+0.22)
			m.beam(eave+rafter-Vector3.UP*0.15,ridge+rafter-Vector3.UP*0.15,0.12,0.18,beam)
			if row%2==0:
				var icicle := eave+Vector3(0,-0.06,z0+0.33)
				m.cylinder(icicle,Vector3.DOWN,0.25+drift0,0.042,0.001,ice,5)
		for dz: float in [-5.25,5.25]:
			m.beam(eave+Vector3.BACK*dz,ridge+Vector3.BACK*dz,0.14,0.20,boards)
			m.beam(eave+Vector3(0,0.16,dz),ridge+Vector3(0,0.21,dz),0.16,0.14,WHITE)
			m.beam(p+Vector3(dx*3.94,4.20,dz*0.74),eave+Vector3(0,-0.18,dz*0.74),0.18,0.18,beam)
	# A projecting glazed dormer and shelter make each lodge more than one box.
	var dormer := p+Vector3(-1.45*side,6.23,1.3)
	m.box(dormer,Vector3(2.01,1.65,2.12),boards)
	_window(m,dormer+Vector3(0,0.04,1.09),Vector3.BACK,trim)
	for dx: float in [-1,1]:
		m.beam(dormer+Vector3(dx*1.22,0.84,0),dormer+Vector3(0,1.62,0),2.72,0.17,beam)
		m.beam(dormer+Vector3(dx*1.22,1.0,0),dormer+Vector3(0,1.78,0),2.78,0.16,WHITE)
	for dx: float in [-1,1]:
		var post := p+Vector3(dx*1.17,1.37,5.18)
		m.box(post,Vector3(0.17,2.74,0.17),beam)
		m.beam(post+Vector3.UP*0.6,post+Vector3(dx*-0.6,1.22,0),0.11,0.11,beam)
	m.box(p+Vector3(0,2.76,4.57),Vector3(2.82,0.12,2.4),beam)
	m.box(p+Vector3(0,2.87,4.57),Vector3(2.91,0.11,2.48),WHITE)

	var flue := p+Vector3(side*2.35,7.23,-1.55)
	m.box(flue,Vector3(0.84,3.53,0.91),Color("845347",0.85))
	m.box(flue+Vector3.UP*1.78,Vector3(1.13,0.22,1.11),beam)
	m.box(flue+Vector3.UP*1.96,Vector3(1.17,0.18,1.13),WHITE)


func _window(m: RefCounted, p: Vector3, face: Vector3, trim: Color) -> void:
	var across := Vector3.UP.cross(face)
	var frame := Basis(across,Vector3.UP,face)
	var timber := Color("392329",0.79)
	m.box(p,Vector3(1.35,1.43,0.13),timber,frame)
	var lit := posmod(hash(Vector3i(roundi(p.x*3),roundi(p.y*5),roundi(p.z*2))),10)<6
	m.box(p+face*0.08,Vector3(1.11,1.21,0.06),Color(0.86,0.63,0.39,0.25) if lit else Color("35393b"),frame)
	m.box(p+face*0.12,Vector3(0.07,1.26,0.05),timber,frame)
	m.box(p+face*0.12,Vector3(1.17,0.08,0.05),timber,frame)
	for dx in [-0.84,0.84]:
		m.box(p+across*dx,Vector3(0.30,1.36,0.1),trim,frame)
		for row in 7:
			m.box(p+across*dx+Vector3.UP*(row*0.17-0.51)+face*0.07,Vector3(0.28,0.10,0.045),trim.darkened(0.18),frame)
		for y: float in [-0.46,0.46]:
			m.box(p+across*dx+Vector3.UP*y+face*0.10,Vector3(0.29,0.032,0.022),beam_color(),frame)
	m.box(p-Vector3.UP*0.72,Vector3(1.57,0.10,0.36),WHITE,frame)


func beam_color() -> Color:
	return Color("282a2a")


func _fence(m: RefCounted, side: int, start: float, end: float) -> void:
	var anchor := Vector3(8.9*side,0,-start)
	for i in floori((end-start)/2.5)+1:
		var at := anchor+Vector3.FORWARD*i*2.5
		m.box(at+Vector3.UP*0.98,Vector3(0.17,1.65,0.18),Color("563629",0.79))
		if i>0:
			for y in [0.84,1.41]:
				m.box(at+Vector3(0,y,1.25),Vector3(0.12,0.21,2.5),Color("9c6040",0.79))
			m.box(at+Vector3(0,1.58,1.25),Vector3(0.18,0.13,2.5),WHITE)
		if i%5==0:
			m.box(at+Vector3.UP*1.98,Vector3(0.26,0.39,0.26),Color(1,0.75,0.38,0.1))
			m.box(at+Vector3.UP*2.20,Vector3(0.41,0.08,0.41),STEEL)
			m.box(at+Vector3.UP*2.28,Vector3(0.42,0.10,0.42),WHITE)


func _cableway(m: RefCounted) -> void:
	for side: int in [-1,1]:
		var foot := Vector3(30*side,0,-56)
		var top := foot+Vector3.UP*(14+4*side)
		m.box(foot,Vector3(2,2,2),Color("9b9c9e",0.85))
		m.beam(foot,top,0.63,0.63,STEEL)
		m.box(top,Vector3(0.61,0.45,6.8),STEEL)
		for z in [-2.6,2.6]:
			m.beam(top-Vector3.UP*2,top+Vector3.BACK*z,0.22,0.22,STEEL)
	for z in [-58.6,-53.4]:
		var prev := Vector3.ZERO
		for j in 13:
			var x := (j-6)*5.0
			var cable := Vector3(x,14.24+x*4.0/30.0-1.6*sin(PI*j/12.0),z)
			if j>0:
				m.beam(prev,cable,0.074,0.074,Color("2a3947"))
			if (j==5 and z<-56) or (j==9 and z>-56):
				var cabin := cable-Vector3.UP*2.47
				m.beam(cable,cabin,0.15,0.15,STEEL)
				m.box(cabin,Vector3(2.55,2.24,2.03),RED)
				m.box(cabin+Vector3.UP*0.27,Vector3(2.59,1.19,2.07),Color("1d394d"))
				for dx in [-1.22,0,1.22]:
					m.box(cabin+Vector3(dx,0.26,0),Vector3(0.12,1.27,2.1),RED)
				m.box(cabin+Vector3.UP*1.18,Vector3(2.64,0.13,2.12),WHITE)
			prev = cable


func ridges(m: RefCounted) -> void:
	# The high snowfields sit behind a second range, then a lower, darker spur.
	rng.seed = 60917
	var erosion := FastNoiseLite.new()
	erosion.seed=60917
	erosion.frequency=0.032
	erosion.fractal_octaves=5
	for layer in 3:
		var radius: float = [532.0,328.0,182.0][layer]
		var steps := 206 if layer<2 else 104
		var rows := 21 if layer<2 else 8
		var grid: Array[PackedVector3Array] = []
		for j in steps+1:
			var col := PackedVector3Array()
			for k in rows+1:
				var f := 2.0*(j+rng.randf_range(-0.27,0.27))/steps-1.0
				var a := f+0.63*f*f*f
				var t := k/float(rows)
				if k>0 and k<rows:
					t += rng.randf_range(-0.29,0.29)/rows
				# Fold the ridge down each flank, opening broad diagonal gullies.
				var drift := (1.0-t)*0.162*sin(7.3*a+layer)
				var lift := _elevation(a+drift,layer)+erosion.get_noise_2d(a*radius,t*radius)*0.027
				if layer>0:
					# Keep the road and approaching traffic visible through the pass.
					var valley := smoothstep(16.0,62.0,absf(sin(a))*radius)
					lift = lerpf(-0.055,lift,valley)
				var r := radius*(0.62+0.38*t)
				var y := lerpf(-0.08,lift,pow(t,0.92))*radius
				col.append(Vector3(sin(a)*r,y,-cos(a)*r))
			grid.append(col)
		_surface(m,grid,Color(layer*0.5,0,0),false)


func _elevation(a: float, layer: int) -> float:
	if layer==2:
		return 0.068+0.138*absf(a)+0.027*sin(a*12.0)+0.009*cos(a*39.0)
	var h := 0.112+0.043*sin(11*a+layer)+0.29*smoothstep(0.42,1.0,absf(a))
	for peak: Vector3 in RANGES[layer]:
		h = maxf(h,peak.y-absf(a-peak.x)*peak.z)
	return h+0.009*sin(47*a+layer)+0.003*cos(124*a)


func _surface(m: RefCounted, rows: Array[PackedVector3Array], tint: Color, flip: bool) -> void:
	# Indexed grid and smooth tangents keep long snowfields continuous.
	var stride := rows[0].size()
	for i in rows.size():
		var prev := rows[maxi(0,i-1)]
		var next := rows[mini(rows.size()-1,i+1)]
		for j in stride:
			var a := next[j]-prev[j]
			var b := rows[i][mini(stride-1,j+1)]-rows[i][maxi(0,j-1)]
			var n := a.cross(b).normalized()
			var k: int = m.verts.size()
			m.verts.append(rows[i][j])
			m.normals.append(-n if flip else n)
			m.colours.append(tint)
			if i>0 and j>0:
				if flip:
					m.indices.append_array([k-stride-1,k-1,k,k-stride-1,k,k-stride])
				else:
					m.indices.append_array([k-stride-1,k,k-1,k-stride-1,k-stride,k])
