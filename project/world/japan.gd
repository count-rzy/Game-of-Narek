extends RefCounted
## Ten 10 m lots on each bank. H/L are high/low homes, M/N are their shop
## variants, S a flowering garden, P the shrine grounds with a pagoda.
const Conifer = preload("conifer.gd")
const STREETS := [
	["MSHNLSPHNM", "NSMSSHNLSH"],
	["NHMMLSHMSL", "MSNLHHNMSN"],
	["SSHLSSLHSS", "LSSNSPSLSS"],
	["HSLSPSSMLH", "LSNSHSLHSS"],
	["MNHSLNHMSN", "HHNMSSMNLH"],
	["SHLSSNSSHS", "SLHSSLSNLS"],
	["HNSLSHMSNL", "NSLSSNSPLM"],
]
const TIMBER := Color("442521",0.79)
const CEDAR := Color("935339",0.79)
const OAK := Color("c78959",0.79)
const CHARRED := Color("382d36",0.79)
const INK := Color("262336")
const SCARLET := Color("df3720")
const GOLD := Color("e9ad53")
const GRANITE := Color("7c7882",0.85)
const PLASTER := [Color("f4e4c6",0.90),Color("e7ba8b",0.90),Color("acb6aa",0.90),Color("c9906c",0.90)]
const CURTAINS := [Color("193562"),Color("b52229"),Color("145755"),Color("71314b")]
const SILK := Color("ffe9bb")
# Alpha selects the finish in scenery.gdshader. All geometry is opaque.
const LANTERN := Color("ff7335",0.10)
const PAPER := Color("ffbc73",0.25)
const TILE := Color("394563",0.45)
var blossoms := preload("../art/mesh_builder.gd").new()
var lanterns := PackedVector3Array()
var rng := RandomNumberGenerator.new()
var details := RandomNumberGenerator.new()


func populate(deco: RefCounted, trees: RefCounted, distant: RefCounted, variant: int) -> void:
	rng.seed = 7981+variant*71
	details.seed = 9223+variant*73
	for side: int in [-1,1]:
		var country := variant in [2,5]
		var street: String = STREETS[variant][0 if side<0 else 1]
		if country:
			street = ("SSLSSSSLSS" if side<0 else "SLSSSSSSLS") if variant==2 else ("SSSSSSLSSS" if side<0 else "SSSLSSSSSS")
		for lot in street.length():
			var p := Vector3(side*(5.74+details.randf_range(0.0,0.58)),0.15,-5-lot*10+details.randf_range(-0.33,0.33))
			if street[lot] in ["S","P"]:
				if country and lot not in [0,5,9]: continue
				_garden(deco,p,side,street[lot]=="P")
			else:
				_house(deco,p,side,street[lot])
			if lot==0 or street[lot]=="S" or details.randf()<0.22:
				_petals(deco,side,p.z+details.randf_range(1.2,3.4))
		_cedars(trees,distant,side)
	if variant in [2,5]:
		_power_lines(deco,1 if variant==2 else -1)
		return
	match variant:
		0:
			_torii(deco,12.0)
			_colonnade(deco,2,27,12)
		1,4:
			_power_lines(deco,-1 if variant==1 else 1)
		2:
			_colonnade(deco,42,77)
		3:
			_torii(deco,35.0)
		6:
			_torii(deco,25.0)
			_torii(deco,35.0)
			_colonnade(deco,60,85)


func _house(m: RefCounted, p: Vector3, side: int, kind: String) -> void:
	var x := Vector3.RIGHT*side
	var w := rng.randf_range(3.30,4.13)
	var depth := rng.randf_range(5.4,6.5)
	var high := kind in ["H","M"]
	var shop := kind in ["N","M"]
	var h := details.randf_range(4.92,5.61) if high else details.randf_range(2.75,3.18)
	var plaster: Color = PLASTER[rng.randi()%PLASTER.size()]
	var frame := TIMBER if shop else CHARRED
	var wooden := not shop and details.randf()<0.56
	var middle := p+x*depth*0.5
	m.box(middle+Vector3.UP*h*0.5,Vector3(depth,h,w*2),plaster)
	m.box(middle,Vector3(depth+0.14,0.62,w*2+0.14),GRANITE)
	m.box(p+Vector3.UP*0.19-x*0.34,Vector3(0.95,0.27,w*2+0.1),frame)
	m.box(p+Vector3.UP*0.31-x*0.40,Vector3(0.94,0.08,w*2+0.18),CEDAR)
	m.box(p+Vector3.UP*0.087-x,Vector3(0.51,0.17,2.0),GRANITE)
	if wooden:
		m.box(middle+Vector3.UP*1.54,Vector3(depth+0.045,2.25,w*2+0.045),CEDAR)
	if wooden:
		for j in 14:
			var z := lerpf(-w,w,j/13.0)
			m.box(p+Vector3(0,1.52,z)-x*0.035,Vector3(0.10,2.19,0.045),CEDAR.darkened(0.22))
	# Stone footings are laid courses rather than a uniform grey slab.
	for j in 10:
		var at := p+Vector3(0,0.10,lerpf(-w+0.3,w-0.3,j/9.0))-x*0.095
		m.box(at,Vector3(0.18,0.32,w*0.18),GRANITE.lightened(0.035*(j%3)))
	for y: float in [0.42,2.51,h-0.02] if high else [0.42,2.51]:
		m.box(middle+Vector3.UP*y,Vector3(depth+0.18,0.21,w*2+0.18),frame)
	for i in 4:
		var z := w*(i/1.5-1.0)
		m.box(p+Vector3(0,h*0.5,z),Vector3(0.25,h,0.18),TIMBER)
		if i==3:
			continue
		var bay := p+Vector3.BACK*(z+w/3)
		if i==1:
			_entrance(m,bay,-x,w*0.61,shop)
		else:
			var lit := (shop and i==2) or details.randf()<0.36
			_window(m,bay+Vector3.UP*1.58,Vector3.BACK,-x,w*0.59,1.31,lit)
			_panel(m,bay+Vector3.UP*0.70-x*0.12,Vector3.BACK,w*0.62,0.46,frame)
			m.box(bay+Vector3.UP*0.86-x*0.13,Vector3(0.30,0.105,w*0.62),CEDAR)
		if high:
			_window(m,bay+Vector3.UP*4.01,Vector3.BACK,-x,w*0.55,1.26,i!=1 and details.randf()<0.66)
	# The gable end faces approaching drivers.
	var end := middle+Vector3.BACK*w
	m.box(end+Vector3.UP*h*0.5,Vector3(0.17,h,0.19),frame)
	m.box(end+Vector3.UP*0.66,Vector3(depth,0.39,0.11),frame)
	for j in range(-2,3):
		var rise := (1.0-absf(j)*0.24)*depth*0.25
		m.box(end+Vector3(j*depth*0.12,h+rise*0.5,0),Vector3(0.13,rise,0.12),frame)
	for k: int in [-1,1]:
		var at := end+x*depth*0.25*k
		_window(m,at+Vector3.UP*1.53,x,Vector3.BACK,depth*0.34,1.32,k==-1 and shop)
		if high:
			_window(m,at+Vector3.UP*4.01,x,Vector3.BACK,depth*0.34,1.23,k==1)
	_roof(m,middle+Vector3.UP*h,depth*0.5,w,plaster)
	var eave_y := 2.49 if high else h-0.06
	for j in range(-7,8):
		var rafter := p+Vector3(0,eave_y,j*w/7.0)-x*0.54
		m.beam(rafter+x*0.54+Vector3.UP*0.18,rafter-x*0.59,0.094,0.105,CEDAR if j%3 else OAK)
	if high:
		var a := p+Vector3.UP*2.98+x*0.03
		var b := p+Vector3.UP*2.56-x*1.09
		var span := Vector3.BACK*(w+0.25)
		m.face(a-span,b-span,b+span,a+span,TILE)
		m.box(b,Vector3(0.18,0.16,span.z*2),INK)
		# Balcony rail along the second-storey windows.
		var rail := p+Vector3.UP*3.51-x*0.32
		m.box(rail-Vector3.UP*0.41,Vector3(0.71,0.13,w*2),TIMBER)
		m.box(rail+Vector3.UP*0.25,Vector3(0.13,0.095,w*2),CEDAR)
		for j in range(-8,9):
			var baluster := rail+Vector3.BACK*w*j/8.0
			_panel(m,baluster,Vector3.BACK,0.072,0.65,TIMBER)
			_panel(m,baluster,x,0.055,0.65,TIMBER)
	if shop or wooden:
		_planter(m,p-x*0.58+Vector3(0,0.35,w-0.61))
	if shop:
		var cloth: Color = CURTAINS[rng.randi()%CURTAINS.size()]
		if absf(p.z+5.0)<0.4:
			cloth = CURTAINS[0 if high else 1]
		_noren(m,p-x*0.42,cloth,side)
		_lantern(m,p-x*0.75+Vector3(0,eave_y-0.50,w-0.25))
		_shop_sign(m,p-x*0.91+Vector3(0,0.35,-w+0.81),side,cloth)
		if high:
			var sign_pos := p-x*0.76+Vector3(0,4.21,w-0.12)
			m.box(sign_pos+Vector3.UP*0.80,Vector3(1.58,0.09,0.10),TIMBER)
			m.box(sign_pos,Vector3(0.62,1.56,0.09),INK)
			_crest(m,sign_pos+Vector3(0,0.38,0.051),Vector3.RIGHT,0.21,GOLD)
			_tea(m,sign_pos+Vector3(0,-0.23,0.051),0.46,SILK)
			for j in [-1,1]:
				m.box(sign_pos+Vector3.UP*j*0.69,Vector3(0.63,0.034,0.11),GOLD)


func _panel(m: RefCounted, p: Vector3, across: Vector3, width: float, height: float, tint: Color) -> void:
	var x := across*width*0.5
	var y := Vector3.UP*height*0.5
	m.face(p-x-y,p+x-y,p+x+y,p-x+y,tint)


func _window(m: RefCounted, p: Vector3, across: Vector3, out: Vector3, width: float, height: float, lit: bool) -> void:
	# Keep the lattice close to each individual panel as the street bends.
	var paper := PAPER.lerp(Color("ff9453",0.25),details.randf()) if lit else Color("746057")
	_panel(m,p+out*0.055,across,width+0.13,height+0.14,TIMBER)
	_panel(m,p+out*0.079,across,width,height,paper)
	var count := 6 if lit else 10
	for j in range(1,count):
		var at := p+across*width*(float(j)/count-0.5)+out*0.108
		_panel(m,at,across,0.08 if j*2==count else 0.039,height,TIMBER)
	for j in [-1,1]:
		_panel(m,p+Vector3.UP*height*j*0.24+out*0.107,across,width,0.044,TIMBER)
	if lit:
		_panel(m,p+out*0.107,across,width,0.033,TIMBER)


func _entrance(m: RefCounted, p: Vector3, out: Vector3, width: float, shop: bool) -> void:
	var door := p+Vector3.UP*1.40
	_panel(m,door+out*0.07,Vector3.BACK,width,2.08,CHARRED)
	for j: int in [-1,1]:
		var leaf := door+Vector3.BACK*(j*width*0.24)
		_panel(m,leaf+out*0.087,Vector3.BACK,width*0.44,1.93,CEDAR)
		_panel(m,leaf+out*0.10+Vector3.UP*0.17,Vector3.BACK,width*0.40,1.42,PAPER if shop else INK)
		for k in range(-2,3):
			var bar := leaf+Vector3.BACK*(k*width*0.072)
			_panel(m,bar+out*0.123+Vector3.UP*0.17,Vector3.BACK,0.062,1.48,TIMBER)
		_panel(m,leaf+out*0.122-Vector3.UP*0.59,Vector3.BACK,width*0.45,0.083,TIMBER)
		m.box(door+Vector3(0,-0.16,0.10*j)+out*0.153,Vector3(0.055,0.26,0.056),GOLD)


func _noren(m: RefCounted, p: Vector3, tint: Color, side: int) -> void:
	m.box(p+Vector3.UP*2.44,Vector3(0.08,0.08,3.55),TIMBER)
	for i in range(-2,3):
		var pos := p+Vector3(0,1.97,0.63*i)
		var cloth := tint.lightened(0.04 if i%2 else 0)
		m.box(pos,Vector3(0.046,0.92,0.583),cloth)
		m.box(pos-Vector3.UP*0.37,Vector3(0.052,0.034,0.583),SILK)
		if i%2==0:
			_crest(m,pos-Vector3.RIGHT*side*0.029,Vector3.BACK,0.19,SILK)


func _crest(m: RefCounted, p: Vector3, across: Vector3, r: float, tint: Color) -> void:
	for i in 5:
		var angle := TAU*i/5.0
		var ray := (across*sin(angle)+Vector3.UP*cos(angle))*r
		var tangent := (across*cos(angle)-Vector3.UP*sin(angle))*r*0.34
		m.face(p+ray*0.18,p+ray*0.66+tangent,p+ray,p+ray*0.66-tangent,tint)


func _tea(m: RefCounted, p: Vector3, size: float, tint: Color) -> void:
	# Hand-lettered 茶 on the tea shops. Coordinates in a one-unit square.
	for line: Vector4 in [
		Vector4(-0.46,0.33,0.46,0.33),Vector4(-0.22,0.47,-0.18,0.19),
		Vector4(0.22,0.47,0.18,0.19),Vector4(0,0.24,-0.47,-0.05),
		Vector4(0,0.24,0.47,-0.05),Vector4(-0.29,-0.12,0.29,-0.12),
		Vector4(0,0.035,0,-0.48),Vector4(-0.14,-0.20,-0.36,-0.40),
		Vector4(0.14,-0.20,0.36,-0.40)]:
		var a := p+Vector3(line.x,line.y,0)*size
		var b := p+Vector3(line.z,line.w,0)*size
		var offset := (b-a).normalized().cross(Vector3.BACK)*size*0.043
		m.face(a+offset,a-offset,b-offset*0.65,b+offset*0.65,tint)


func _shop_sign(m: RefCounted, p: Vector3, side: int, tint: Color) -> void:
	# A standing nobori at the far end of the shop veranda.
	var pole := p+Vector3.RIGHT*side*0.31
	m.box(pole+Vector3.UP*1.03,Vector3(0.046,2.06,0.046),OAK)
	m.box(p+Vector3.UP*1.98,Vector3(0.79,0.048,0.048),OAK)
	var banner := p+Vector3.UP*1.12
	_panel(m,banner,Vector3.RIGHT,0.58,1.68,tint)
	_crest(m,banner+Vector3(0,0.47,0.012),Vector3.RIGHT,0.21,SILK)
	_tea(m,banner+Vector3(0,-0.12,0.012),0.47,SILK)
	for y in [-0.74,-0.67]:
		_panel(m,banner+Vector3(0,y,0.01),Vector3.RIGHT,0.57,0.025,GOLD)


func _planter(m: RefCounted, p: Vector3) -> void:
	var ceramic := Color("355268") if details.randf()<0.5 else Color("ab5033")
	m.cylinder(p+Vector3.UP*0.18,Vector3.UP,0.36,0.17,0.27,ceramic,9,false)
	m.cylinder(p+Vector3.UP*0.37,Vector3.UP,0.066,0.29,0.29,ceramic.lightened(0.2),9,false)
	m.cylinder(p+Vector3.UP*0.37,Vector3.UP,0.01,0.28,0.28,TIMBER,8)
	var heart := p+Vector3.UP*0.38
	for j in 19:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,2.4*j)
		var tip := heart+axis*details.randf_range(0.19,0.40)+Vector3.UP*details.randf_range(0.18,0.85)
		var bend := heart.lerp(tip,0.64)+Vector3.UP*0.12
		var edge := axis.cross(Vector3.UP)*0.091
		var leaf := Color("274835").lerp(Color("79933c"),details.randf())
		m.face(heart,bend+edge,tip,bend-edge,leaf)


func _petals(m: RefCounted, side: int, z: float) -> void:
	for j in 29:
		var curb := j%3!=0
		var x := 3.56+details.randf_range(0,0.63) if curb else 3.37-details.randf_range(0,0.28)
		var p := Vector3(x*side,0.164 if curb else 0.021,z+details.randf_range(-1.54,1.54))
		var v := Vector3.RIGHT.rotated(Vector3.UP,details.randf()*TAU)*details.randf_range(0.029,0.071)
		var w := v.cross(Vector3.UP)*0.6
		m.face(p-v,p+w,p+v+Vector3.UP*0.009,p-w,Color("f497af").lerp(Color("fff1de"),details.randf()))


func _roof(m: RefCounted, base: Vector3, half_depth: float, w: float, plaster: Color) -> void:
	var ridge := base+Vector3.UP*(half_depth*0.54)
	var span := Vector3.BACK*(w+0.53)
	m.box(ridge,Vector3(0.24,0.21,span.z*2+0.36),INK)
	for k: int in [-1,1]:
		var end := Vector3.BACK*k*w
		var dx := Vector3.RIGHT*half_depth
		m.face(base+end-dx,base+end+dx,ridge+end,ridge+end,plaster)
		m.box(ridge+span*k,Vector3(0.30,0.41,0.24),TILE)
		var edge := half_depth+1.04
		var curve: Array[Vector3] = []
		for row in 9:
			var t := float(row)/8
			var y := half_depth*0.54*pow(1.0-t,1.6)+0.14*pow(t,8)
			curve.append(base+Vector3(k*edge*t,y,0))
		for row in 8:
			var a := curve[row]
			var b := curve[row+1]
			m.face(a-span,b-span,b+span,a+span,TILE)
			for z: Vector3 in [span,-span]:
				m.beam(a+z,b+z,0.16,0.13,INK)
			# Twelve raised tile runs, each follows the curved roof rather than lying flat.
			for column in 13:
				var line := Vector3.BACK*lerpf(-span.z,span.z,column/12.0)+Vector3.UP*0.038
				m.beam(a+line,b+line,0.059,0.045,TILE.lightened(0.12))
		var eave := curve[8]
		m.box(eave-Vector3.UP*0.07,Vector3(0.16,0.19,span.z*2),TIMBER)
		for j in 13:
			var tip := eave+Vector3.BACK*lerpf(-span.z,span.z,j/12.0)
			m.cylinder(tip+Vector3.UP*0.047,Vector3.RIGHT*k,0.21,0.073,0.073,TILE,8,false)
			# Exposed bracket below each third rafter catches grazing sunlight.
			if j%3==0:
				m.beam(tip-Vector3.UP*0.17,tip-Vector3.RIGHT*k*0.84-Vector3.UP*0.45,0.15,0.13,TIMBER)
		m.beam(eave-Vector3.UP*0.19-span,eave-Vector3.UP*0.19+span,0.12,0.10,INK)
		# Ridge is built from overlapping cap tiles.
		if k==1:
			for j in 17:
				var cap := ridge+Vector3(0,0.14,lerpf(-span.z,span.z,j/16.0))
				m.cylinder(cap,Vector3.BACK,0.44,0.13,0.12,TILE,8,false)


func _lantern(m: RefCounted, p: Vector3) -> void:
	lanterns.append(p)
	m.cylinder(p,Vector3.UP,0.38,0.21,0.21,LANTERN,12,false)
	for k: int in [-1,1]:
		var axis := Vector3.UP*k
		m.cylinder(p+axis*0.255,axis,0.13,0.21,0.125,LANTERN,12,false)
		m.cylinder(p+axis*0.347,axis,0.06,0.13,0.13,INK,12,false)
	m.box(p+Vector3.UP*0.456,Vector3(0.035,0.20,0.035),INK)


func _pillar(m: RefCounted, p: Vector3, h: float, r: float) -> void:
	m.box(p+Vector3.UP*0.26,Vector3(r*2.65,0.39,r*2.65),GRANITE)
	m.cylinder(p+Vector3.UP*(h+0.40)*0.5,Vector3.UP,h-0.4,r,r*0.81,SCARLET,10,false)
	m.cylinder(p+Vector3.UP*0.68,Vector3.UP,0.52,r*1.09,r*1.09,INK,10,false)
	m.cylinder(p+Vector3.UP*0.96,Vector3.UP,0.058,r*1.11,r*1.11,GOLD,10,false)
	m.cylinder(p+Vector3.UP*0.50,Vector3.UP,0.035,r*1.11,r*1.11,GOLD,10,false)
	m.cylinder(p+Vector3.UP*(h-0.33),Vector3.UP,0.17,r*0.90,r*1.25,GOLD,10,false)
	m.box(p+Vector3.UP*(h-0.16),Vector3(r*2.6,0.22,r*2.6),INK)
	m.box(p+Vector3.UP*(h-0.04),Vector3(r*2.99,0.068,r*2.99),SCARLET)


func _torii(m: RefCounted, distance: float) -> void:
	var p := Vector3.FORWARD*distance
	for side: int in [-1,1]:
		_pillar(m,p+Vector3.RIGHT*4.18*side,6.06,0.37)
		_lantern(m,p+Vector3(3.24*side,4.16,0))
		m.box(p+Vector3(5.29*side,4.92,0),Vector3(0.25,0.42,0.36),INK)
		m.box(p+Vector3(5.12*side,4.92,0),Vector3(0.067,0.42,0.37),GOLD)
		var bracket := p+Vector3(4.18*side,5.52,0)
		m.box(bracket,Vector3(1.15,0.17,0.72),SCARLET)
		m.box(bracket+Vector3.UP*0.19,Vector3(1.60,0.15,0.85),TIMBER)
		for i in 3:
			var a := p+Vector3(side*(2.55+i*1.24),5.96+0.055*i*i,0)
			var b := p+Vector3(side*(2.55+(i+1)*1.24),5.96+0.055*(i+1)*(i+1),0)
			m.beam(a,b,0.82,0.37,SCARLET)
			m.beam(a+Vector3.UP*0.17,b+Vector3.UP*0.17,0.86,0.057,GOLD)
			m.beam(a+Vector3.UP*0.29,b+Vector3.UP*0.29,0.98,0.23,INK)
	m.box(p+Vector3.UP*5.96,Vector3(5.12,0.37,0.82),SCARLET)
	m.box(p+Vector3.UP*6.13,Vector3(5.12,0.057,0.86),GOLD)
	m.box(p+Vector3.UP*6.25,Vector3(5.12,0.23,0.98),INK)
	m.box(p+Vector3.UP*4.92,Vector3(10.85,0.39,0.32),SCARLET)
	m.box(p+Vector3.UP*5.45,Vector3(0.70,1.08,0.31),GOLD)
	m.box(p+Vector3.UP*5.45,Vector3(0.61,0.99,0.34),INK)
	_crest(m,p+Vector3(0,5.45,0.18),Vector3.RIGHT,0.26,GOLD)
	# Shimenawa with folded white streamers, well above vehicle clearance.
	var prev := p+Vector3(-4.18,4.82,0.25)
	for i in range(-7,9):
		var knot := p+Vector3(4.18*i/8.0,4.31+0.51*i*i/64.0,0.25)
		m.beam(prev,knot,0.09,0.09,Color("bd8641"))
		prev = knot
		if i%3==0:
			for j in 3:
				var a := knot+Vector3(-0.085,-j*0.14,0)
				var b := a+Vector3(0.14,-0.18,0)
				m.face(a,a+Vector3.RIGHT*0.18,b+Vector3.RIGHT*0.18,b,SILK)


func _colonnade(m: RefCounted, first: int, last: int, gate := -1) -> void:
	for side: int in [-1,1]:
		for d in range(first,last+1,5):
			var foot := Vector3(4.18*side,0,-d)
			if d!=gate:
				_pillar(m,foot,3.40,0.205)
			if d!=last:
				var rail := foot+Vector3(0,3.35,-2.5)
				m.box(rail,Vector3(0.30,0.37,5.0),SCARLET)
				m.box(rail+Vector3.UP*0.25,Vector3(0.54,0.14,5.0),INK)
				_lantern(m,rail-Vector3.UP*0.74)


func _garden(m: RefCounted, p: Vector3, side: int, shrine: bool) -> void:
	var x := Vector3.RIGHT*side
	m.box(p+Vector3.UP*0.09,Vector3(0.46,0.59,9.94),GRANITE)
	if details.randf()<0.61:
		for j in range(-9,10):
			_panel(m,p+Vector3(0,0.79,0.46*j),Vector3.BACK,0.135,0.94,TIMBER)
		for y in [0.55,1.07]:
			m.box(p+Vector3.UP*y,Vector3(0.17,0.12,9.94),CEDAR)
	else:
		m.box(p+Vector3.UP*0.65,Vector3(0.38,0.56,9.94),PLASTER[0])
		m.box(p+Vector3.UP*0.94,Vector3(0.57,0.15,9.94),TILE)
	for j in range(-2,3):
		var hedge := p+x*details.randf_range(1.72,3.85)+Vector3.BACK*1.68*j
		_shrub(hedge,details.randf_range(0.8,1.54))
		if not shrine:
			_shrub(hedge+x*8.0-Vector3.BACK*0.81*j,details.randf_range(1.7,3.1))
	for i in [-1,1]:
		m.box(p+Vector3(0,0.65,i*4.58),Vector3(0.55,1.56,0.52),TIMBER)
		m.box(p+Vector3(0,1.43,i*4.58),Vector3(0.73,0.19,0.70),TILE)
	var lamp := p-x*0.82+Vector3.BACK*3.09
	m.box(lamp+Vector3.UP*0.12,Vector3(0.68,0.24,0.68),GRANITE)
	m.cylinder(lamp+Vector3.UP*0.69,Vector3.UP,0.91,0.19,0.13,GRANITE,6,false)
	m.box(lamp+Vector3.UP*1.15,Vector3(0.64,0.15,0.64),GRANITE)
	m.box(lamp+Vector3.UP*1.45,Vector3(0.43,0.45,0.43),PAPER)
	for j in [-1,1]:
		m.box(lamp+Vector3(0.22*j,1.45,0),Vector3(0.055,0.45,0.49),INK)
	m.cylinder(lamp+Vector3.UP*1.84,Vector3.UP,0.34,0.54,0.12,TILE,8)
	m.box(lamp+Vector3.UP*2.08,Vector3(0.16,0.16,0.16),GRANITE)
	if shrine:
		_pagoda(m,p+x*8.5)
		return
	var root := p+x*1.72
	var fork := root+Vector3.UP*2.67+x*rng.randf_range(-0.69,0.67)
	_branch(m,root-Vector3.UP*0.23,fork,0.29)
	for j in 5:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/5.0+rng.randf_range(-0.33,0.33))
		var reach := 0.4 if j==0 else rng.randf_range(1.96,2.82)
		var elbow := fork+dir*reach*0.62+Vector3.UP*0.83
		var tip := fork+dir*reach+Vector3.UP*(3.65 if j==0 else rng.randf_range(1.52,2.58))
		_branch(m,fork,elbow,0.15)
		_branch(m,elbow,tip,0.092)
		_flowers(tip,1.8)
		_flowers(tip+dir*1.05-Vector3.UP*0.52,1.04)


func _shrub(p: Vector3, r: float) -> void:
	var tint := Color("274031").lerp(Color("779035"),details.randf())
	tint.a = 0.5
	_spray(p+Vector3.UP*r*0.23,r,0.61,details.randf_range(-0.4,0.4),tint)


func _branch(m: RefCounted, a: Vector3, b: Vector3, r: float) -> void:
	m.cylinder((a+b)*0.5,(b-a).normalized(),a.distance_to(b),r,r*0.57,TIMBER,6,false)


func _flowers(p: Vector3, r: float) -> void:
	var angle := rng.randf_range(-0.5,0.5)
	var tint := Color("e892b3").lerp(Color.WHITE,rng.randf_range(0.46,1.0))
	_spray(p,r,1.0,angle,tint)


func _spray(p: Vector3, r: float, aspect: float, angle: float, tint: Color) -> void:
	for i in 3:
		var x := Vector3.RIGHT.rotated(Vector3.UP,angle+i*PI/3.0)*r*1.26
		var y := Vector3.UP.rotated(x.normalized(),rng.randf_range(-0.65,0.65))*r*aspect
		var u := 0.001 if rng.randf()<0.5 else 0.501
		blossoms.face(p-x-y,p+x-y,p+x+y,p-x+y,tint)
		blossoms.uvs.append_array([Vector2(u,1),Vector2(u+0.498,1),Vector2(u+0.498,0),Vector2(u,0)])


func _pagoda(m: RefCounted, p: Vector3) -> void:
	for floor_index in 4:
		var base := p+Vector3.UP*floor_index*3.36
		var w := 2.93-floor_index*0.41
		m.box(base+Vector3.UP*1.46,Vector3(2*w,3.74,2*w),PLASTER[0])
		m.box(base+Vector3.UP*2.34,Vector3(2*w+0.77,0.32,2*w+0.77),SCARLET)
		for k in 4:
			var axis := Vector3.RIGHT.rotated(Vector3.UP,k*PI*0.5)
			var along := axis.cross(Vector3.UP)
			for j in range(-2,3):
				m.box(base+axis*w+along*w*0.5*j+Vector3.UP*1.37,Vector3(0.19,3.29,0.19),SCARLET)
			for sign_x: int in [-1,1]:
				var a := base+axis*(w+1.70)+Vector3.UP*2.51
				var b := a+along*(w+1.70)*sign_x+Vector3.UP*0.47
				var inner := 0.0 if floor_index==3 else w-0.45
				var c := base+axis*inner+Vector3.UP*3.78
				m.face(a,b,c+along*inner*sign_x,c,TILE)
				m.beam(a,b,0.24,0.17,INK)
	m.cylinder(p+Vector3.UP*14.3,Vector3.UP,3.6,0.18,0.06,GOLD,8)
	for i in 5:
		var radius := 0.51-i*0.062
		m.cylinder(p+Vector3.UP*(14.36+i*0.26),Vector3.UP,0.09,radius,radius,GOLD,8)


func _power_lines(m: RefCounted, side: int) -> void:
	for d in range(2,96,30):
		var p := Vector3(4.43*side,0,-d)
		m.cylinder(p+Vector3.UP*3.69,Vector3.UP,7.29,0.16,0.105,GRANITE,8)
		m.box(p+Vector3.UP*7.0,Vector3(2.16,0.14,0.14),TIMBER)
		for dx in [-0.83,0.83]:
			var a := p+Vector3(dx,7.22,0)
			m.box(a,Vector3(0.10,0.32,0.10),INK)
			if d<92:
				var prev := a
				for i in range(1,5):
					var b := a+Vector3(0,-0.83*sin(i*PI/4.0),-7.5*i)
					m.beam(prev,b,0.035,0.035,INK)
					prev = b


func _cedars(trees: RefCounted, distant: RefCounted, side: int) -> void:
	for i in 42:
		var p := Vector3(side*rng.randf_range(23.0,46.0),-0.2,rng.randf_range(-99.0,-1.0))
		var h := rng.randf_range(8.0,18.0)
		var axis := Vector3.RIGHT*h*rng.randf_range(0.14,0.22)
		var u := 0.002 if i%2==0 else 0.502
		if i%5==0:
			Conifer.grow(trees,p,h,false,hash(p))
		for mesh in [trees,distant]:
			if mesh==trees and i%5==0: continue
			mesh.face(p-axis,p+axis,p+axis+Vector3.UP*h,p-axis+Vector3.UP*h,Color("82a9a6"))
			mesh.uvs.append_array([Vector2(u,1),Vector2(u+0.496,1),Vector2(u+0.496,0),Vector2(u,0)])
