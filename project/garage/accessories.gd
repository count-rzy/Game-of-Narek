extends RefCounted
const Batch = preload("../art/mesh_builder.gd")
const Coach = preload("../art/coachwork.gd")
const DARK := Color("181b20")
const METAL := Color("969eac")


static func rim(kind: int, s: float) -> ArrayMesh:
	var m := Batch.new()
	Coach.wheel(m,s,true,false)
	var axis := Vector3.RIGHT*s
	var spokes := 6 if kind==1 else 10
	var alloy := Color("df974e") if kind==1 else Color("e4eff6")
	var r := 0.209 if kind==1 else 0.224
	var hub := axis*0.159
	m.cylinder(axis*0.138,axis,0.012,r,r,DARK,36)
	Coach.ring(m,hub,axis,r-0.017,r,0.008,alloy,44)
	Coach.ring(m,hub,axis,r,r+0.009,-0.022,METAL,44)
	Coach.ring(m,axis*0.146,axis,0.08,r-0.034,0.001,Color("45474e"),40)
	m.box(axis*0.149+Vector3.BACK*0.121,Vector3(0.012,0.13,0.058),Color("db321b"))
	for i in spokes:
		var ray := Vector3.UP.rotated(axis,i*TAU/spokes)
		var normal := axis.cross(ray)
		var root := hub+ray*0.041
		var outer := hub+ray.rotated(axis,0.085)*(r-0.006)
		if kind==1:
			m.face(root-normal*0.018,root+normal*0.018,outer+normal*0.024,outer-normal*0.024,alloy)
			m.beam(root,outer,0.012,0.015,alloy)
		else:
			m.beam(root,outer+normal*0.023,0.011,0.017,alloy)
			m.beam(root,outer-normal*0.018,0.011,0.013,METAL)
	m.cylinder(hub,axis,0.02,0.061,0.051,alloy,24)
	m.cylinder(hub+axis*0.014,axis,0.01,0.033,0.033,DARK,24)
	for j in 5:
		var v := Vector3.UP.rotated(axis,TAU*j/5.0)
		m.cylinder(hub+axis*0.013+v*0.044,axis,0.013,0.008,0.008,Coach.EDGE,6)
	m.smooth_normals(0.88)
	return m.to_mesh()


# All aero pieces are lofted to the original Fastback shell rather than placed
# at fixed coordinates from the old square car. This is visual geometry only.
const Body = preload("../art/fastback.gd")
const SATIN := Color("30343a")
const EDGE_LIP := Color("40444a")


static func _centre(ring: PackedVector3Array) -> Vector3:
	var p := Vector3.ZERO
	for v in ring: p+=v
	return p/float(ring.size())


# A closed series of polygon sections. Determine outward normals independently
# of axis / mirror direction, so the curved surfaces light correctly on both sides.
static func _loft(m: RefCounted, rows: Array[PackedVector3Array], tint: Color) -> void:
	var stride := rows[0].size()
	for i in range(1,rows.size()):
		var a := rows[i-1]
		var b := rows[i]
		var centre := (_centre(a)+_centre(b))*0.5
		for j in stride:
			var k := (j+1)%stride
			var normal := (a[k]-a[j]).cross(b[k]-a[j])
			if normal.dot((a[j]+a[k]+b[k]+b[j])*0.25-centre)>0.0:
				m.face(a[j],a[k],b[k],b[j],tint)
			else:
				m.face(a[j],b[j],b[k],a[k],tint)
	for i: int in [0,rows.size()-1]:
		var ring := rows[i]
		var centre := _centre(ring)
		var outward := centre-_centre(rows[1 if i==0 else rows.size()-2])
		for j in stride:
			var k := (j+1)%stride
			if (ring[k]-ring[j]).cross(centre-ring[j]).dot(outward)>0.0:
				m.face(ring[j],ring[k],centre,centre,tint)
			else:
				m.face(ring[k],ring[j],centre,centre,tint)


static func _rocker(m: RefCounted, side: float, track: bool) -> void:
	# Clip longitudinal extent before the flared arch transitions. The broadest
	# point of each section is referenced to the actual sill instead of the axle.
	var rows: Array[PackedVector3Array]=[]
	for i in 19:
		var z := lerpf(-0.875,0.875,i/18.0)
		var taper := 0.10+0.90*smoothstep(0.0,0.18,0.875-absf(z))
		var sill := Body.side_point(z,0.014,side)
		var upper := Body.side_point(z,0.097,side)
		var x := absf(upper.x)
		var base := absf(sill.x)
		var reach := (0.048 if track else 0.025)*taper
		var drop := (0.023 if track else 0.013)*taper
		var y := sill.y
		rows.append(PackedVector3Array([
			Vector3(side*(x-0.012),upper.y+0.004,z),
			Vector3(side*(x+0.009*taper),upper.y-0.006,z),
			Vector3(side*(x+reach),y+0.009,z),
			Vector3(side*(x+reach*0.76),y-drop+0.006,z),
			Vector3(side*(x+reach*0.35),y-drop,z),
			Vector3(side*(base-0.022),y-drop+0.006,z),
			Vector3(side*(base-0.034),y+0.032,z)]))
	_loft(m,rows,SATIN)


static func _splitter(m: RefCounted,track: bool) -> void:
	# The lip wraps into the nose corners and is above the vulnerable undertray
	# plane. No rectangular end plates beyond the front bumper.
	var rows: Array[PackedVector3Array]=[]
	var extent := 0.77 if track else 0.72
	for i in 19:
		var x := lerpf(-extent,extent,i/18.0)
		var wrap := smoothstep(0.40,extent,absf(x))
		var nose := (-2.332 if track else -2.298)+0.154*wrap
		var back := -2.095+0.052*wrap
		var bottom := (0.231 if track else 0.248)+0.044*wrap
		rows.append(PackedVector3Array([
			Vector3(x,0.332+0.035*wrap,back),
			Vector3(x,bottom+0.035,nose+0.028),
			Vector3(x,bottom+0.012,nose),
			Vector3(x,bottom,nose+0.011),
			Vector3(x,bottom+0.002,back+0.015),
			Vector3(x,bottom+0.018,back+0.025)]))
	_loft(m,rows,SATIN)


static func _diffuser(m: RefCounted) -> void:
	# A rising ramp tucked between the twin exhausts. The swept exit remains
	# behind their outlets and the bumper, unlike a flat plank projecting out.
	var rows: Array[PackedVector3Array]=[]
	for i in 13:
		var x := lerpf(-0.497,0.497,i/12.0)
		var wrap := smoothstep(0.30,0.497,absf(x))
		var exit_z := 2.232-0.060*wrap
		var exit_y := 0.308+0.018*wrap
		var entry_y := 0.212+0.023*wrap
		rows.append(PackedVector3Array([
			Vector3(x,entry_y+0.024,1.77),
			Vector3(x,exit_y+0.009,exit_z-0.022),
			Vector3(x,exit_y,exit_z),
			Vector3(x,exit_y-0.018,exit_z-0.008),
			Vector3(x,entry_y,1.80),
			Vector3(x,entry_y+0.008,1.77)]))
	_loft(m,rows,SATIN)
	# Four thin swept vanes with beveled sections. Their lower edge rises with
	# the floor instead of sticking down/back as a row of rectangular beams.
	for x: float in [-0.345,-0.115,0.115,0.345]:
		var vane: Array[PackedVector3Array]=[]
		for i in 8:
			var t := float(i)/7.0
			var z := lerpf(1.86,2.211,t)-0.033*smoothstep(0.30,0.345,absf(x))*t
			var y := lerpf(0.229,0.294,t)
			var h := 0.009+0.043*sin(pow(t,0.78)*PI*0.5)
			var w := 0.007+0.003*sin(PI*t)
			var side := x+signf(x)*0.012*t
			vane.append(PackedVector3Array([
				Vector3(side-w,y+0.012,z),Vector3(side+w,y+0.012,z),
				Vector3(side+w,y-h+0.008,z),Vector3(side+w*0.45,y-h,z),
				Vector3(side-w*0.45,y-h,z),Vector3(side-w,y-h+0.008,z)]))
		_loft(m,vane,DARK)


static func _ducktail(m: RefCounted) -> void:
	# Street kit is a low, deck-hugging lip with the same rounded plan as
	# the boot lid, rather than a freestanding bar on two awkward blocks.
	var rows: Array[PackedVector3Array]=[]
	for i in 21:
		var x := lerpf(-0.704,0.704,i/20.0)
		var fade := 0.08+0.92*(1.0-smoothstep(0.53,0.704,absf(x)))
		var sweep := 0.064*smoothstep(0.36,0.704,absf(x))
		var lead := 1.996-sweep
		var tail := 2.195-sweep
		var base := Body.deck_y(lead,x)-0.012
		var edge := Body.deck_y(tail,x)
		rows.append(PackedVector3Array([
			Vector3(x,base,lead),Vector3(x,base+0.023*fade,lead+0.035),
			Vector3(x,edge+0.067*fade,tail-0.016),
			Vector3(x,edge+0.059*fade,tail+0.003),
			Vector3(x,edge+0.011,tail+0.007),
			Vector3(x,edge-0.014,tail-0.019)]))
	_loft(m,rows,SATIN)


static func _wing(m: RefCounted) -> void:
	# Compact race airfoil (rounded leading edge, tapered trailing edge).
	# Span stays within the fenders and below the original roof crown.
	var rows: Array[PackedVector3Array]=[]
	for i in 21:
		var x := lerpf(-0.807,0.807,i/20.0)
		var tip := smoothstep(0.50,0.807,absf(x))
		var z := 1.922+0.065*tip
		var y := 1.156+0.043*tip
		var chord := 1.0-0.10*tip
		rows.append(PackedVector3Array([
			Vector3(x,y-0.009,z-0.143*chord),
			Vector3(x,y+0.011,z-0.143*chord),
			Vector3(x,y+0.030,z-0.108*chord),
			Vector3(x,y+0.032,z-0.044*chord),
			Vector3(x,y+0.024,z+0.046*chord),
			Vector3(x,y+0.011,z+0.113*chord),
			Vector3(x,y+0.003,z+0.115*chord),
			Vector3(x,y-0.019,z+0.019*chord),
			Vector3(x,y-0.023,z-0.072*chord),
			Vector3(x,y-0.019,z-0.122*chord)]))
	_loft(m,rows,SATIN)
	for side: float in [-1,1]:
		var x := side*0.486
		var rows_mount: Array[PackedVector3Array]=[]
		for i in 6:
			var t := float(i)/5.0
			var z := lerpf(1.853,1.957,t)
			var y := lerpf(Body.deck_y(1.853,x)-0.009,1.151,t)
			var width := lerpf(0.029,0.018,smoothstep(0.0,0.5,t))
			var depth := 0.040+0.015*pow(2.0*t-1.0,2.0)
			var xx := x+side*0.025*t
			var a := PackedVector3Array()
			for j in 10:
				var phase := TAU*j/10.0
				a.append(Vector3(xx+cos(phase)*width,y,z+sin(phase)*depth))
			rows_mount.append(a)
		_loft(m,rows_mount,SATIN)
		# Swept, rounded side plate, less than 15 cm high.
		var ends: Array[PackedVector3Array]=[]
		for xx: float in [0.798,0.817]:
			ends.append(PackedVector3Array([
				Vector3(side*xx,1.125,1.875),Vector3(side*xx,1.222,1.860),
				Vector3(side*xx,1.250,1.909),Vector3(side*xx,1.237,2.075),
				Vector3(side*xx,1.219,2.101),Vector3(side*xx,1.147,2.062)]))
		_loft(m,ends,EDGE_LIP)


static func kit(kind: int) -> ArrayMesh:
	if kind!=1 and kind!=2:
		return null
	var m := Batch.new()
	var track := kind==2
	for side: float in [-1,1]:
		_rocker(m,side,track)
	_splitter(m,track)
	if track:
		_diffuser(m)
		_wing(m)
	else:
		_ducktail(m)
	m.smooth_normals(0.83)
	return m.to_mesh()
