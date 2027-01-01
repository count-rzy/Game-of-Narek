extends RefCounted
## Cross-section loft and shared mechanical parts. -Z is the front axle.
const Batch = preload("mesh_builder.gd")
const RUBBER := Color("16171b")
const SEAM := Color("191b1e")
const EDGE := Color("d0cbbd")
const HUB := Color("625d55")
const CHROME := Color("aaa99e")
const LENS := Color("260e0c")
const GLASS := Color("1a2d39")

# Rounded rectangular panel in a transverse (XY) or side (ZY) plane.
static func panel(m: RefCounted, p: Vector3, size: Vector2, radius: float, depth: float, c: Color, side := 0.0) -> void:
	var u := Vector3.RIGHT if side==0 else Vector3.BACK
	var n := Vector3.BACK*depth if side==0 else Vector3.RIGHT*side*depth
	var points := PackedVector3Array()
	for corner in 4:
		var angle := corner*PI/2
		var dx := signf(cos(angle+PI/4))
		var dy := signf(sin(angle+PI/4))
		for i in 5:
			var a := angle+i*PI/8.0
			points.append(p+u*((size.x*0.5-radius)*dx+radius*cos(a))+Vector3.UP*((size.y*0.5-radius)*dy+radius*sin(a)))
	for i in points.size():
		var a := points[i]
		var b := points[(i+1)%points.size()]
		m.face(p+n,a+n,b+n,p+n,c)
		m.face(a,b,b+n,a+n,c.darkened(0.16))


static func ring(m: RefCounted, p: Vector3, axis: Vector3, inner: float, outer: float, depth: float, c: Color, steps := 32) -> void:
	var v := Vector3.UP
	for i in steps:
		var next := Vector3.UP.rotated(axis,TAU*(i+1)/steps)
		m.face(p+v*inner,p+v*outer+axis*depth,p+next*outer+axis*depth,p+next*inner,c)
		v = next


# Revolved tyre with a rounded carcass and actual circumferential tread
# channels. Shared by stock and upgraded player wheels, original radius.
static func _revolve(m: RefCounted,axis: Vector3,sections: Array,tint: Color,steps: int) -> void:
	# One vertex per ring coordinate, not four duplicate vertices per quad.
	# Cross-section tangent determines the geometric normal of both sidewalls,
	# tread grooves and rolled steel, including the opposite wheel orientation.
	var start: int=m.verts.size()
	for k in sections.size():
		var section: Vector2=sections[k]
		var lo: Vector2=sections[maxi(0,k-1)]
		var hi: Vector2=sections[mini(k+1,sections.size()-1)]
		var t: Vector2=(hi-lo).normalized()
		for i in steps:
			var radial:=Vector3.UP.rotated(axis,TAU*i/steps)
			m.verts.append(axis*section.x+radial*section.y)
			m.normals.append((radial*t.x-axis*t.y).normalized())
			m.colours.append(tint)
			if k>0:
				var j:=posmod(i+1,steps)
				var a:=start+(k-1)*steps+i
				var b:=start+(k-1)*steps+j
				var c:=start+k*steps+j
				var d:=start+k*steps+i
				m.indices.append_array([a,c,b,a,d,c])

static func _detailed_wheel(m: RefCounted,side: float,stock: bool) -> void:
	var axis:=Vector3.RIGHT*side
	var rubber:=Color("202124",0.50)
	# Cross-section follows the bead, bulging sidewall, rounded shoulder and
	# tread. Thin channels are actual recessed radial sections, not raised bars.
	var section: Array=[Vector2(-0.130,0.226),Vector2(-0.136,0.275),Vector2(-0.139,0.302),
		Vector2(-0.130,0.323),Vector2(-0.112,0.337),Vector2(-0.090,0.344),
		Vector2(-0.068,0.347),Vector2(-0.056,0.347),Vector2(-0.051,0.343),Vector2(-0.043,0.343),
		Vector2(-0.039,0.347),Vector2(-0.006,0.347),Vector2(0.0,0.342),Vector2(0.006,0.347),
		Vector2(0.039,0.347),Vector2(0.043,0.343),Vector2(0.051,0.343),Vector2(0.056,0.347),
		Vector2(0.068,0.347),Vector2(0.090,0.344),Vector2(0.112,0.337),Vector2(0.130,0.323),
		Vector2(0.139,0.302),Vector2(0.136,0.275),Vector2(0.130,0.226)]
	_revolve(m,axis,section,rubber,64)
	# The brake rotor is behind the spokes and its outer rim is visible.
	m.cylinder(axis*0.064,axis,0.025,0.194,0.194,Color("484640"),48)
	m.cylinder(axis*0.079,axis,0.007,0.185,0.185,Color("797670"),48)
	for j in 18:
		var v:=Vector3.UP.rotated(axis,TAU*j/18.0)
		m.cylinder(axis*0.085+v*0.155,axis,0.003,0.007,0.007,SEAM,8)
	if not stock: return
	# Stamped steel dish, bright lip and genuine open windows between eight
	# pressed spokes: dark rotor is behind them, not painted onto a solid disc.
	var rim:=axis*0.145
	_revolve(m,axis,[Vector2(0.094,0.235),Vector2(0.122,0.242),Vector2(0.146,0.241),Vector2(0.151,0.230),Vector2(0.141,0.216),Vector2(0.122,0.205),Vector2(0.102,0.198)],Color("b0aca1"),64)
	for j in 8:
		var a:=TAU*j/8.0
		var inner:=0.084
		var outer:=0.208
		var ray:=Vector3.UP.rotated(axis,a)
		var v0:=ray.rotated(axis,-0.19);var v1:=ray.rotated(axis,0.19)
		var w0:=ray.rotated(axis,-0.12);var w1:=ray.rotated(axis,0.12)
		var p0:=axis*0.125+v0*inner;var p1:=axis*0.125+v1*inner
		var p2:=axis*0.106+w1*outer;var p3:=axis*0.106+w0*outer
		m.face(p0,p1,p2,p3,Color("8f8b83"))
		m.face(p1,p1-axis*0.021,p2-axis*0.020,p2,Color("595957"))
		m.face(p3,p3-axis*0.020,p0-axis*0.021,p0,Color("595957"))
		m.beam(p0+axis*0.005,p3+axis*0.005,0.006,0.007,Color("b4b0a7"))
	m.cylinder(axis*0.139,axis,0.025,0.091,0.078,CHROME,40)
	m.cylinder(axis*0.156,axis,0.009,0.039,0.037,Color("565653"),32)
	for i in 5:
		var v:=Vector3.UP.rotated(axis,TAU*i/5.0)
		m.cylinder(axis*0.158+v*0.058,axis,0.017,0.011,0.011,EDGE,6)
	m.cylinder(rim+Vector3.UP*0.220,axis,0.030,0.005,0.006,RUBBER,10)


static func wheel(m: RefCounted, side: float, detailed: bool, stock := true) -> void:
	if detailed:
		_detailed_wheel(m,side,stock)
		return
	var axis := Vector3.RIGHT*side
	var steps := 64 if detailed else 20
	var radius := 0.347
	var width := 0.131
	var rubber := Color("16171b",0.5)
	m.cylinder(Vector3.ZERO,axis,0.166,radius,radius,rubber,steps,false)
	for s in [-1.0,1.0]:
		var dir := axis*float(s)
		ring(m,dir*0.109,dir,0.331,radius,-0.026,Color("212327",0.5),steps)
		ring(m,dir*width,dir,0.304,0.331,-0.022,Color("25272b",0.5),steps)
		ring(m,dir*width,dir,0.222,0.304,0,Color("25272b",0.5),steps)
	if detailed:
		# Chevron tread has a recessed-looking charcoal valley, on stock and alloys.
		for i in 64:
			var v := Vector3.UP.rotated(axis,TAU*i/64.0)
			for s: float in [-1.0,1.0]:
				var a := v*0.347+axis*(s*0.015)
				var b := v.rotated(axis,0.062)*0.347+axis*(s*0.076)
				m.beam(a,b,0.011,0.007,Color("35373a",0.5))
		ring(m,axis*0.132,axis,0.276,0.282,0.002,Color("353637",0.5),steps)
	var rim := axis*(width+0.005)
	m.cylinder(axis*0.104,axis,0.032,0.225,0.225,SEAM,steps)
	if not stock:
		return
	ring(m,rim,axis,0.20,0.226,-0.004,CHROME,steps)
	ring(m,rim,axis,0.184,0.20,0.012,EDGE,steps)
	ring(m,rim,axis,0.09,0.184,-0.012,HUB,steps)
	var holes := 10 if detailed else 6
	for i in holes:
		var ray := Vector3.UP.rotated(axis,TAU*i/holes)
		var across := axis.cross(ray)
		var a := rim+ray*0.106
		var b := rim+ray*0.174
		m.face(a-across*0.018,a+across*0.018,b+across*0.031,b-across*0.031,SEAM)
		m.beam(a+across*0.023,b+across*0.035,0.009,0.009,CHROME)
	m.cylinder(rim,axis,0.026,0.092,0.082,CHROME,steps)
	m.cylinder(rim+axis*0.019,axis,0.024,0.05,0.038,HUB,16)
	if not detailed:
		return
	for i in 5:
		var v := Vector3.UP.rotated(axis,TAU*i/5.0)
		m.cylinder(rim+axis*0.017+v*0.066,axis,0.014,0.012,0.011,EDGE,6)



static func _section(stations: Array, z: float) -> Vector3:
	for i in range(1,stations.size()):
		var b: Vector3 = stations[i]
		if z<=b.z:
			var a: Vector3 = stations[i-1]
			return a.lerp(b,(z-a.z)/(b.z-a.z))
	return stations.back()


static func lower_shell(body: RefCounted, trim: RefCounted, stations: Array, axles: Array, color: Color, sport: bool) -> void:
	var zs: Array[float] = []
	for section: Vector3 in stations:
		zs.append(section.z)
	for z: float in axles:
		zs.append(z-0.43)
		zs.append(z+0.43)
		for k in 25:
			zs.append(z-0.399*cos(PI*k/24.0))
	zs.sort()
	for side: float in [-1.0,1.0]:
		var prev := PackedVector3Array()
		var old_z := -100.0
		for z in zs:
			if z-old_z<0.0001:
				continue
			var profile := _section(stations,z)
			var nearest := minf(absf(z-axles[0]),absf(z-axles[1]))
			var fender := 1.0-smoothstep(0.18,0.86,nearest)
			var w := profile.x+fender*(0.067 if sport else 0.032)
			var h := profile.y
			var sill := 0.21+0.113*smoothstep(1.75,2.24,absf(z))
			var lip := 1.0-smoothstep(0.40,0.46,nearest)
			var arch := 0.342+sqrt(maxf(0.0,0.399*0.399-nearest*nearest))
			var y := lerpf(sill,arch,lip)
			var shoulder := h-0.103
			var skin := PackedVector3Array([
				Vector3(side*(w-0.075+lip*0.091),y,z),
				Vector3(side*(w-0.032+lip*0.064),y+(shoulder-y)*0.16,z),
				Vector3(side*(w-0.012+lip*0.041),y+(shoulder-y)*0.47,z),
				Vector3(side*(w+lip*0.012),shoulder-0.014,z),
				Vector3(side*(w-0.003),shoulder+0.03,z),
				Vector3(side*(w-0.021),h-0.026,z),
				Vector3(side*(w-0.069),h+0.017*fender,z),
				Vector3(side*(w-0.125),h+0.021*fender,z),
				Vector3(side*(0.66 if sport else 0.61),h-0.012,z),
				Vector3(0,h+0.013,z)
			])
			if not prev.is_empty():
				for k in range(1,skin.size()):
					if side>0:
						body.face(prev[k-1],prev[k],skin[k],skin[k-1],color)
					else:
						body.face(prev[k-1],skin[k-1],skin[k],prev[k],color)
				var inset := Vector3.LEFT*side*0.29
				trim.face(prev[0],skin[0],skin[0]+inset,prev[0]+inset,SEAM)
				trim.beam(prev[0],skin[0],0.025,0.029,RUBBER)
				if nearest<0.44:
					trim.beam(prev[0]+Vector3.UP*0.018,skin[0]+Vector3.UP*0.018,0.016,0.019,CHROME)
				if absf(z)<1.98:
					var out := Vector3.RIGHT*side*0.008
					trim.beam(prev[3]+out,skin[3]+out,0.016,0.018,SEAM)
			prev = skin
			old_z = z
		for z: float in axles:
			trim.cylinder(Vector3(0.66*side,0.345,z),Vector3.RIGHT*side,0.10,0.381,0.381,SEAM,24)
	trim.box(Vector3(0,0.312,0),Vector3(1.4,0.19,3.85),RUBBER)


# Each station describes the edge of the roof and the sill directly below it.
# Tilted windows and the rolled transition to the roof share a single border.
static func cabin(body: RefCounted, metal: RefCounted, glass: RefCounted, sections: Array, c: Color, cargo: bool) -> void:
	for side: float in [-1.0,1.0]:
		var prev := PackedVector3Array()
		for i in sections.size():
			var row: Array = sections[i]
			var z: float = row[0]
			var y: float = row[1]
			var w: float = row[2]
			var base := Vector3(side*float(row[3]),float(row[4]),z)
			var panel := PackedVector3Array([base,Vector3(side*w,y,z),
				Vector3(side*(w-0.024),y+0.029,z),Vector3(side*(w-0.105),y+0.052,z),Vector3(0,y+0.072,z)])
			if i>0:
				var is_pillar: bool = row[5]
				var is_roof: bool = row[6]
				for k in range(1,panel.size()):
					var painted := is_pillar if k==1 else is_roof or k==2
					var m: RefCounted = body if painted else glass
					var tint := c if painted else GLASS
					if side>0:
						m.face(prev[k-1],prev[k],panel[k],panel[k-1],tint)
					else:
						m.face(prev[k-1],panel[k-1],panel[k],prev[k],tint)
				if not is_pillar:
					metal.beam(prev[0],base,0.018,0.024,CHROME)
					metal.beam(prev[1],panel[1],0.023,0.028,SEAM)
				if not is_roof:
					metal.beam(prev[2],panel[2],0.026,0.024,EDGE)
				if is_pillar and not cargo:
					metal.beam(prev[2],panel[2],0.017,0.021,CHROME)
			prev = panel


static func lamps(m: RefCounted, lights: RefCounted, p: Vector3, axis: Vector3, radius: float, rear: bool) -> void:
	m.cylinder(p,axis,0.042,radius*1.1,radius*1.06,SEAM,32)
	var lens := p+axis*0.028
	ring(m,lens,axis,radius*0.9,radius*1.05,0.009,EDGE)
	ring(m,lens+axis*0.009,axis,radius*1.05,radius*1.09,-0.018,HUB)
	var filter := Color("b30905") if rear else Color("e4cf99")
	lights.cylinder(lens,axis,0.014,radius*0.91,radius*0.86,filter,32)
	ring(m,lens+axis*0.009,axis,radius*0.52,radius*0.59,0.0,LENS if rear else HUB)
	var inner := lens+axis*0.011
	m.cylinder(inner,axis,0.004,radius*0.5,radius*0.5,Color("630904") if rear else EDGE,24)
	ring(m,inner+axis*0.004,axis,radius*0.21,radius*0.28,0.0,Color("ed3820") if rear else CHROME)
	for k in range(-3,4):
		var v := radius*k*0.164
		var h := sqrt(radius*radius*0.76-v*v)
		m.box(lens+Vector3(v,0,0)+axis*0.016,Vector3(0.0025,h*2,0.002),Color("741814") if rear else CHROME)


static func plate(parent: Node3D, m: RefCounted, p: Vector3, text: String) -> void:
	panel(m,p,Vector2(0.50,0.157),0.016,0.012,SEAM)
	panel(m,p+Vector3.BACK*0.014,Vector2(0.475,0.134),0.008,0.006,Color("e3d8b8"))
	for s: float in [-1,1]:
		m.cylinder(p+Vector3(0.21*s,0.041,0.021),Vector3.BACK,0.005,0.006,0.006,HUB,6)
	var label := Label3D.new()
	label.text = text
	label.font_size = 56
	label.outline_size = 0
	label.pixel_size = 0.00145
	label.modulate = Color("12191b")
	label.position = p+Vector3.BACK*0.024
	label.visibility_range_end = 26.0
	parent.add_child(label)
