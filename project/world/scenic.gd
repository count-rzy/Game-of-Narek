extends RefCounted
## Seven reusable sector geometries per route; no streaming-time mesh builds.
## The valley is genuine geometry, and the continuous asphalt is the deck.
const Profile = preload("profile.gd")
const DECK_IN := 16.0
const DECK_OUT := 84.0
const WATER_Y := -10.4
const WATER := Color(0.12,0.31,0.35,0.94)
const CONCRETE := Color(0.48,0.49,0.44,0.85)
const STEEL := Color("526b78")
const DARK_STEEL := Color("34454c")
const SNOW_BANK_X := [5.60,5.85,6.06,6.37,6.96,7.65,8.60,9.55]
const SNOW_BANK_Y := [-0.05,0.015,0.315,0.6525,0.75,0.6075,0.2775,0.11]
# Whole biomes, not unrelated randomly chosen lots. The first 200 m lead
# to a landmark bridge; later blocks shuffle their sequence deterministically.
const PATTERNS := [
	[0,1,3,2,2,6,4,4,5,0,6,1,3,5,4,0],
	[0,2,6,1,1,4,3,5,0,4,2,6,3,5,4,0],
	[0,1,4,2,5,5,3,6,1,0,4,2,5,3,6,0]
]

static func variant_for(i: int, route: int) -> int:
	if i<0: return 0
	var block := floori(float(i)/16.0)
	var k := posmod(i,16)
	if block==0: return PATTERNS[route][k]
	# The first and last slots are compatible adjoining transition templates.
	if k==0 or k==15: return 0
	var shuffle := posmod(hash(Vector2i(block,route+938)),14)
	return PATTERNS[route][1+posmod(k-1+shuffle,14)]

static func bridge(route: int, variant: int) -> bool:
	return (route==Profile.ALPINE and variant==3) or (route==Profile.WINTER and variant==6)

static func rural(route: int, variant: int) -> bool:
	return route==Profile.JAPAN and variant in [2,5]

static func valley_depth(d: float) -> float:
	return 14.3*smoothstep(10.0,36.0,d)*(1.0-smoothstep(64.0,90.0,d))

static func winter_bank(x: float) -> float:
	if x<5.60: return -0.055
	for i in range(1,SNOW_BANK_X.size()):
		if x<=SNOW_BANK_X[i]:
			return lerpf(SNOW_BANK_Y[i-1],SNOW_BANK_Y[i],(x-SNOW_BANK_X[i-1])/(SNOW_BANK_X[i]-SNOW_BANK_X[i-1]))
	return 0.11

static func valley_shift(x: float) -> float:
	return 3.7*sin(x*0.055)+1.5*sin(x*0.162)

static func valley_ground(x: float,d: float,winter: bool) -> float:
	# A gently meandering erosion cut, not a rectangular trench. Both ends
	# still meet the ordinary roadside profile exactly at the sector boundary.
	var fade := smoothstep(0.0,13.0,minf(d,100.0-d))
	var deep := valley_depth(d+valley_shift(x)*fade)
	var base := winter_bank(absf(x)) if winter else -0.05
	var variation := 0.95*sin(x*0.14+0.11*d)+0.52*cos(x*0.31-d*0.20)+0.31*sin(x*0.57+d*0.38)
	var outer_rise := smoothstep(72.0,116.0,absf(x))*(2.2+0.75*sin(d*0.09+x*0.07))*fade
	return base-deep+variation*smoothstep(0.0,4.0,deep)*smoothstep(3.0,18.0,absf(x))+outer_rise

static func _row(m: RefCounted, points: PackedVector3Array, colours: PackedColorArray, previous: int, side: int) -> int:
	# Indexed terrain grids: smooth normals and a small vertex budget.
	var start: int=m.verts.size()
	for j in points.size():
		m.verts.append(points[j]);m.normals.append(Vector3.UP);m.colours.append(colours[j])
		if previous>=0 and j>0:
			var a := previous+j-1;var b := previous+j;var c := start+j;var d := start+j-1
			if side>0: m.indices.append_array([a,c,b,a,d,c])
			else: m.indices.append_array([a,b,c,a,c,d])
	return start

static func gorge(terrain: RefCounted, deco: RefCounted, winter: bool) -> void:
	# Full cross-section down to the river bed, including underneath the bridge.
	var spans := [0.0,3.0,5.25,5.60,5.85,6.06,6.37,6.96,7.65,8.60,9.55,10.7,12,14,16,18,20,23,25,28,34,36,42,48,55,62,69,76,82,91,102,116]
	var land := Color(0.91,0.95,1.0,0.5) if winter else Color(0.35,0.48,0.29,0.5)
	for side in [-1,1]:
		var start: int=terrain.verts.size()
		var previous := -1
		for d in range(0,101,Profile.STEP):
			var row := PackedVector3Array()
			var colors := PackedColorArray()
			for x: float in spans:
				var p := Vector3(x*side,valley_ground(x*side,d,winter),-d)
				row.append(p)
				# On the deep valley slopes use the same rock PBR as the cliffs;
				# colour bands interpolate smoothly along the grass/snow rim.
				var rocky := smoothstep(0.7,6.3,valley_depth(d))*(1.0-smoothstep(48.0,80.0,x)*0.25)
				colors.append(land.lerp(Color(0.36,0.34,0.31,0.05),rocky))
			previous=_row(terrain,row,colors,previous,side)
		var stride := spans.size()
		var rows := 51
		for i in rows:
			for j in stride:
				var n := start+i*stride+j
				var a: Vector3 = terrain.verts[start+mini(i+1,rows-1)*stride+j]-terrain.verts[start+maxi(i-1,0)*stride+j]
				var b: Vector3 = terrain.verts[start+i*stride+mini(j+1,stride-1)]-terrain.verts[start+i*stride+maxi(j-1,0)]
				var normal := a.cross(b).normalized()
				terrain.normals[n]=normal if normal.y>0 else -normal
		# An extended wing and rock skirt meet the distant foothill mesh, so the
		# gorge never ends against an exposed black void from an overhead view.
		for d in range(0,100,Profile.STEP):
			var x: float = side*116.0
			var a := Vector3(x,valley_ground(x,d,winter),-d)
			var b := Vector3(x,valley_ground(x,d+Profile.STEP,winter),-d-Profile.STEP)
			terrain.face(a,b,Vector3(x,-35.0,b.z),Vector3(x,-35.0,a.z),Color(0.34,0.35,0.32,0.05))
	# Wider distant river valley meets the mountain skirts, with irregular banks.
	for j in range(-116,116,4):
		var centre0 := 50.0-valley_shift(j)
		var centre1 := 50.0-valley_shift(j+4)
		terrain.face(Vector3(j,WATER_Y,-centre0+9.0),Vector3(j+4,WATER_Y,-centre1+9.0),Vector3(j+4,WATER_Y,-centre1-9.0),Vector3(j,WATER_Y,-centre0-9.0),WATER if not winter else Color(0.19,0.36,0.43,0.94))
	# Real pier bents and abutments connect the continuous road to the ground.
	for d: float in [DECK_IN,DECK_OUT]:
		var bottom := minf(-1.7,valley_ground(0,d,winter)-0.6)
		deco.box(Vector3(0,bottom*0.5-0.4,-d),Vector3(13.0,-bottom+0.75,3.4),CONCRETE)
		for side in [-1,1]:
			deco.beam(Vector3(side*6.10,-0.14,-d),Vector3(side*9.3,bottom-0.21,-d-signf(d-50)*7),1.18,0.9,CONCRETE)
	for d: float in [35.0,65.0]:
		var bottom := valley_ground(0,d,winter)-0.35
		for side in [-1,1]:
			var x: float = side*3.0
			deco.box(Vector3(x,bottom+0.38,-d),Vector3(3.3,0.75,3.25),CONCRETE.darkened(0.18))
			deco.cylinder(Vector3(x,(bottom-1.4)*0.5,-d),Vector3.UP,-1.4-bottom,1.10,0.82,CONCRETE,8)
		deco.box(Vector3(0,-1.45,-d),Vector3(9.5,0.85,2.3),CONCRETE)
		deco.beam(Vector3(-3.0,-4.8,-d),Vector3(3.0,-4.8,-d),0.78,0.78,CONCRETE)
	# The deck has edge girders, underdeck girders and a continuous soffit.
	for d in range(int(DECK_IN),int(DECK_OUT),2):
		for side: int in [-1,1]:
			var x: float=side*6.15
			deco.face(Vector3(side*5.25,-0.018,-d),Vector3(x,-0.018,-d),Vector3(x,-0.018,-d-2),Vector3(side*5.25,-0.018,-d-2),CONCRETE)
			deco.face(Vector3(x,-0.018,-d),Vector3(x,-1.14,-d),Vector3(x,-1.14,-d-2),Vector3(x,-0.018,-d-2),CONCRETE)
			deco.beam(Vector3(side*3.9,-1.36,-d),Vector3(side*3.9,-1.36,-d-2),0.32,0.62,DARK_STEEL)
		deco.face(Vector3(-6.15,-1.14,-d),Vector3(-6.15,-1.14,-d-2),Vector3(6.15,-1.14,-d-2),Vector3(6.15,-1.14,-d),CONCRETE)
	# A dimensional through arch, clearly recognizable from the driver's view.
	# Every support is outboard of the existing road/guard-rail collision edge.
	var coating := Color("70818c") if winter else STEEL
	for side: int in [-1,1]:
		for j in 22:
			var a := arch_point(side,j/22.0)
			var b := arch_point(side,(j+1)/22.0)
			deco.beam(a,b,0.30,0.44,coating)
			deco.beam(Vector3(a.x,0.30,a.z),Vector3(b.x,0.30,b.z),0.18,0.34,DARK_STEEL)
			if j%2==0:
				deco.beam(a,Vector3(a.x,0.20,a.z),0.11,0.12,coating)
				deco.box(Vector3(a.x,0.12,a.z),Vector3(0.42,0.25,0.52),CONCRETE)
				if j>0: deco.box(a,Vector3(0.36,0.49,0.36),coating.lightened(0.045))
		for d in [DECK_IN,DECK_OUT]:
			deco.box(Vector3(side*6.48,0.46,-d),Vector3(1.22,0.92,1.80),CONCRETE)
	for j in range(6,18,3):
		var a := arch_point(-1,j/22.0)
		var b := arch_point(1,j/22.0)
		deco.beam(a,b,0.19,0.26,coating)
		var next := arch_point(1,(j+2)/22.0)
		deco.beam(a,next,0.10,0.12,coating)
	# Original guardrails remain alongside the arch; modest end chevrons.
	for d in [DECK_IN-2,DECK_OUT+2]:
		for side in [-1,1]:
			var at := Vector3(side*6.42,1.01,-d)
			deco.box(at,Vector3(0.48,1.18,0.14),Color("e9b33f"))
			for j in 3:
				deco.beam(at+Vector3(-0.20,0.4-j*0.28,0.08),at+Vector3(0.20,0.20-j*0.28,0.08),0.045,0.10,Color("242829"))

static func arch_point(side: int,t: float) -> Vector3:
	return Vector3(side*6.48,0.72+6.25*4.0*t*(1.0-t),-lerpf(DECK_IN,DECK_OUT,t))

static func rural_fields(terrain: RefCounted, deco: RefCounted, variant: int) -> void:
	# Irrigation field parcels, low raised dyke paths, planted rows and drainage.
	# Lots closer to the kerb remain open, so countryside is a genuine change
	# from the dense wooden town rather than a differently coloured town.
	for side in [-1,1]:
		for row in 4:
			var d0 := 6.0+row*23.0
			var d1 := d0+17.8
			for col in 2:
				var x0: float = side*(14.8+col*8.4)
				var x1: float = side*(22.4+col*8.4)
				var tint := Color(0.25+0.035*posmod(row+col+variant,3),0.40,0.17,0.82)
				terrain.face(Vector3(x0,0.052,-d0),Vector3(x1,0.052,-d0),Vector3(x1,0.052,-d1),Vector3(x0,0.052,-d1),tint)
				for edge in [x0,x1]:
					deco.beam(Vector3(edge,0.06,-d0),Vector3(edge,0.06,-d1),0.23,0.21,Color("7f7852"))
				for d in [d0,d1]:
					deco.beam(Vector3(x0,0.06,-d),Vector3(x1,0.06,-d),0.26,0.21,Color("96835c"))
				# Each field has separated rows; mesh rather than decorative image.
				for j in 11:
					var x: float=lerpf(x0,x1,(j+1)/12.0)
					for k in 3:
						var start:=lerpf(d0,d1,k/3.0)+0.54
						var end:=lerpf(d0,d1,(k+1)/3.0)-0.54
						var c:=tint.lightened(0.14+0.025*posmod(j+k,3))
						terrain.face(Vector3(x-0.12,0.05,-start),Vector3(x,0.30,-start),Vector3(x,0.30,-end),Vector3(x-0.12,0.05,-end),c)
						terrain.face(Vector3(x,0.30,-start),Vector3(x+0.12,0.05,-start),Vector3(x+0.12,0.05,-end),Vector3(x,0.30,-end),c.darkened(0.09))
			# Sparse post-and-rail fence and concrete channel near road.
			var channel_x: float=side*9.4
			terrain.face(Vector3(channel_x-0.37,0.014,-d0),Vector3(channel_x+0.37,0.014,-d0),Vector3(channel_x+0.37,0.014,-d1),Vector3(channel_x-0.37,0.014,-d1),Color(0.16,0.25,0.22,0.94))
			for d in [d0,d0+6,d0+12,d1]:
				deco.box(Vector3(side*11.0,0.43,-d),Vector3(0.11,0.86,0.11),Color("756d53"))
			for y in [0.29,0.64]:
				deco.beam(Vector3(side*11.0,y,-d0),Vector3(side*11.0,y,-d1),0.09,0.09,Color("8b8262"))
