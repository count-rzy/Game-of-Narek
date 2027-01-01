extends RefCounted
## Original 1970s-inspired coachbuilt coupe: continuous compound surfaces.
## Coordinates and axle hard-points deliberately match the playable chassis.
const Coach = preload("coachwork.gd")
const BLACK := Color("171b20")
const TRIM := Color("b3b4ad")
const GLASS := Color("23333c")
const PROFILE := [
	Vector3(0.76,0.75,-2.28),Vector3(0.85,0.84,-2.12),
	Vector3(0.91,0.92,-1.65),Vector3(0.92,0.945,-1.39),
	Vector3(0.865,0.902,-0.80),Vector3(0.855,0.875,-0.10),
	Vector3(0.875,0.912,0.55),Vector3(0.955,1.012,1.38),
	Vector3(0.947,0.985,1.77),Vector3(0.85,0.914,2.18)]

static func profile(z: float) -> Vector3:
	for i in range(1,PROFILE.size()):
		if z <= PROFILE[i].z:
			var a: Vector3 = PROFILE[i-1]
			var b: Vector3 = PROFILE[i]
			var t := clampf((z-a.z)/(b.z-a.z),0,1)
			var pre: Vector3 = PROFILE[maxi(0,i-2)]
			var post: Vector3 = PROFILE[mini(PROFILE.size()-1,i+1)]
			var r := a.cubic_interpolate(b,pre,post,t)
			r.z = z
			return r
	return PROFILE.back()

static func bodywork(body: RefCounted, trim: RefCounted, color: Color) -> void:
	var zs: Array[float] = []
	for i in 59:
		zs.append(lerpf(-2.28,2.18,float(i)/58))
	for axle: float in [-1.39,1.39]:
		for i in 29:
			zs.append(axle-0.418*cos(PI*i/28.0))
	zs.sort()
	for side: float in [-1,1]:
		var previous := PackedVector3Array()
		var old := -100.0
		for z in zs:
			if z-old<0.00001: continue
			old=z
			var p := profile(z)
			var distance := minf(absf(z+1.39),absf(z-1.39))
			var arch_blend := 1.0-smoothstep(0.418,0.47,distance)
			var arch := 0.348+sqrt(maxf(0.0,0.418*0.418-distance*distance))
			var bottom := lerpf(0.215+0.10*smoothstep(1.80,2.28,absf(z)),arch,arch_blend)
			var flare := 1.0-smoothstep(0.25,0.81,distance)
			var w := p.x+flare*0.055
			var row := PackedVector3Array()
			# Rolled sill, concave door skin and muscular upper fender, not a box loft.
			for i in 8:
				var t := float(i)/7
				var x := w-0.085*pow(1.0-t,2)-0.026*sin(t*PI)
				x += arch_blend*0.043*(1.0-t)
				var y := lerpf(bottom,p.y-0.058,t)
				row.append(Vector3(side*x,y,z))
			for i in range(1,10):
				var t := float(i)/9
				var x := w*cos(t*PI*0.5)
				var crown := 0.058*sin(t*PI*0.5)
				# Broad hood crown drops into two sculpted fender channels.
				var hood := (1.0-smoothstep(-0.9,-0.65,z))*0.043*pow(sin(t*PI*0.5),4)
				row.append(Vector3(side*x,p.y-0.058+crown+hood,z))
			if not previous.is_empty():
				for j in range(1,row.size()):
					# Open the cabin under the glass, retaining the sculpted shoulder.
					if j>10 and z>-0.80 and z<1.76: continue
					if side>0: body.face(previous[j-1],previous[j],row[j],row[j-1],color)
					else: body.face(previous[j-1],row[j-1],row[j],previous[j],color)
				var inset := Vector3.LEFT*side*0.22
				trim.face(previous[0],row[0],row[0]+inset,previous[0]+inset,BLACK)
				if distance<0.465:
					trim.beam(previous[0],row[0],0.018,0.019,BLACK)
					body.beam(previous[0]+Vector3.UP*0.012,row[0]+Vector3.UP*0.012,0.026,0.020,color)
			previous=row
		# Recessed door shut line follows the new waist, and a bright sill edge.
		var door := [Vector3(side*0.865,0.874,-0.79),Vector3(side*0.849,0.65,-0.76),
			Vector3(side*0.807,0.291,-0.72),Vector3(side*0.844,0.29,0.55),Vector3(side*0.891,0.90,0.63)]
		for i in range(1,door.size()): trim.beam(door[i-1],door[i],0.006,0.006,BLACK)
		trim.beam(Vector3(side*0.832,0.236,-0.89),Vector3(side*0.868,0.236,0.87),0.032,0.038,BLACK)
		trim.beam(Vector3(side*0.851,0.272,-0.9),Vector3(side*0.886,0.272,0.91),0.013,0.016,TRIM)
		# Hood panel gap and cowl louvers are flush, not stuck-on black stripes.
		for i in 24:
			var z0 := lerpf(-2.055,-0.83,float(i)/24)
			var z1 := lerpf(-2.055,-0.83,float(i+1)/24)
			trim.beam(Vector3(side*0.63,profile(z0).y+0.018,z0),Vector3(side*0.63,profile(z1).y+0.018,z1),0.005,0.004,BLACK)
		for j in 8:
			trim.beam(Vector3(side*(0.10+j*0.048),0.932,-0.866),Vector3(side*(0.10+j*0.048),0.926,-0.79),0.010,0.008,BLACK)
	trim.box(Vector3(0,0.27,0),Vector3(1.42,0.12,3.85),BLACK)

static func _surface(m: RefCounted, metal: RefCounted, rows: Array, color: Color, columns: int, mold: bool) -> void:
	var previous := PackedVector3Array()
	for row: Vector4 in rows:
		var next := PackedVector3Array()
		for j in columns+1:
			var u := -1.0+2.0*j/columns
			# Real transverse curvature, including the glass, gives continuous highlights.
			next.append(Vector3(row.z*u,row.y+row.w*(1.0-u*u),row.x))
		if not previous.is_empty():
			for j in columns:
				m.face(previous[j],next[j],next[j+1],previous[j+1],color)
			if mold:
				for k in [0,columns]: metal.beam(previous[k],next[k],0.018,0.016,TRIM)
		previous=next
	if mold:
		for edge: Vector4 in [rows.front(),rows.back()]:
			for j in columns:
				var u := -1.0+2.0*j/columns
				var v := -1.0+2.0*(j+1)/columns
				metal.beam(Vector3(edge.z*u,edge.y+edge.w*(1-u*u),edge.x),Vector3(edge.z*v,edge.y+edge.w*(1-v*v),edge.x),0.018,0.018,BLACK)

static func canopy(body: RefCounted, trim: RefCounted, glass: RefCounted, color: Color) -> void:
	var front: Array = []
	var roof: Array = []
	var rear: Array = []
	for i in 11:
		var t := float(i)/10
		front.append(Vector4(lerpf(-0.825,-0.12,t),lerpf(0.928,1.326,t)+0.027*sin(PI*t),lerpf(0.761,0.661,t),0.045))
	for i in 17:
		var t := float(i)/16
		roof.append(Vector4(lerpf(-0.15,0.72,t),1.329+0.031*sin(PI*t),0.679-0.015*sin(PI*t),0.064))
	for i in 19:
		var t := float(i)/18
		rear.append(Vector4(lerpf(0.727,1.77,t),lerpf(1.326,0.983,t)+0.041*sin(PI*t),lerpf(0.649,0.739,t),0.043))
	_surface(glass,trim,front,GLASS,20,true)
	_surface(body,trim,roof,color,20,true)
	_surface(glass,trim,rear,GLASS,20,true)
	for s: float in [-1,1]:
		var a := Vector3(s*0.79,0.925,-0.82)
		var b := Vector3(s*0.677,1.326,-0.12)
		var c := Vector3(s*0.68,1.326,0.70)
		var d := Vector3(s*0.873,0.944,1.22)
		# Separate main window and recessed quarter light with a slim B-pillar.
		var lower_b := Vector3(s*0.851,0.931,0.55)
		var upper_b := Vector3(s*0.675,1.346,0.53)
		glass.face(a,b,upper_b,lower_b,GLASS)
		glass.face(lower_b,upper_b,c,d,GLASS)
		body.beam(a,b,0.052,0.038,color)
		trim.beam(a,b,0.016,0.017,BLACK)
		trim.beam(b,upper_b,0.022,0.026,TRIM)
		trim.beam(upper_b,c,0.023,0.026,TRIM)
		trim.beam(a,lower_b,0.023,0.021,TRIM)
		trim.beam(lower_b,d,0.023,0.021,TRIM)
		trim.beam(lower_b,upper_b,0.041,0.036,BLACK)
		trim.beam(c,d,0.036,0.032,BLACK)
		# Swept C-pillar connects curved backlight to the rounded rear haunch.
		var last := PackedVector3Array()
		for i in 19:
			var t := float(i)/18
			var row: Vector4 = rear[i]
			var inner := Vector3(s*(row.z+0.014),row.y,row.x)
			var outer := c.lerp(d,t/0.47) if t<0.47 else d.lerp(Vector3(s*0.93,0.984,1.77),(t-0.47)/0.53)
			outer.z=row.x
			var current := PackedVector3Array()
			for j in 5:
				var u := float(j)/4
				current.append(inner.lerp(outer,u)+Vector3.UP*0.025*sin(PI*u)*sin(PI*t))
			if not last.is_empty():
				for j in 4:
					if s>0: body.face(last[j],current[j],current[j+1],last[j+1],color)
					else: body.face(last[j],last[j+1],current[j+1],current[j],color)
			last=current
		# Flush handle recess and a small metal pull.
		Coach.panel(trim,Vector3(s*0.901,0.785,0.41),Vector2(0.205,0.057),0.022,0.011,BLACK,s)
		trim.beam(Vector3(s*0.917,0.797,0.34),Vector3(s*0.917,0.797,0.48),0.015,0.020,TRIM)
		# A long mirror stem and rounded metal housing, no floating square plate.
		trim.beam(Vector3(s*0.866,0.942,-0.67),Vector3(s*1.012,1.011,-0.66),0.026,0.028,BLACK)
		Coach.panel(trim,Vector3(s*1.027,1.039,-0.67),Vector2(0.17,0.101),0.043,0.059,TRIM,s)
		Coach.panel(trim,Vector3(s*1.089,1.039,-0.67),Vector2(0.143,0.077),0.033,0.006,Color("354755"),s)
	# Thin parked wipers on the bottom of the curved windscreen.
	for s: float in [-1,1]:
		trim.beam(Vector3(s*0.51,0.970,-0.80),Vector3(s*0.18,1.02,-0.67),0.011,0.011,BLACK)

static func interior(m: RefCounted) -> void:
	# A real cabin under the tinted glass: two seats, dashboard, wheel and tunnel.
	var leather := Color("22282b")
	var seam := Color("3c4141")
	m.box(Vector3(0,0.43,0.14),Vector3(1.34,0.14,1.75),BLACK)
	for side: float in [-1,1]:
		var x := side*0.355
		m.box(Vector3(side*0.761,0.68,0.13),Vector3(0.026,0.34,1.61),leather)
		Coach.panel(m,Vector3(x,0.76,0.66),Vector2(0.49,0.55),0.10,0.11,leather)
		Coach.panel(m,Vector3(x,0.77,0.642),Vector2(0.34,0.42),0.065,-0.014,seam)
		m.box(Vector3(x,0.552,0.38),Vector3(0.48,0.13,0.52),leather)
		Coach.panel(m,Vector3(x,1.095,0.69),Vector2(0.27,0.17),0.075,0.08,leather)
		for j in 5:
			m.beam(Vector3(x-0.148,0.60+j*0.063,0.625),Vector3(x+0.148,0.60+j*0.063,0.625),0.007,0.006,leather)
	Coach.panel(m,Vector3(0,0.84,-0.61),Vector2(1.29,0.20),0.07,0.19,BLACK)
	for x: float in [-0.47,-0.29]:
		m.cylinder(Vector3(x,0.865,-0.401),Vector3.BACK,0.012,0.056,0.056,seam,20)
		m.beam(Vector3(x,0.865,-0.389),Vector3(x+0.024,0.895,-0.389),0.004,0.004,TRIM)
	var wheel := Vector3(-0.37,0.925,-0.225)
	var axis := Vector3(0,0.37,0.93).normalized()
	Coach.ring(m,wheel,axis,0.147,0.172,0.018,BLACK,40)
	Coach.ring(m,wheel+axis*0.018,axis,0.147,0.172,-0.018,leather,40)
	m.cylinder(wheel,axis,0.035,0.045,0.041,BLACK,16)
	for i in 3:
		var ray := Vector3.RIGHT.rotated(axis,TAU*i/3)
		m.beam(wheel+ray*0.04,wheel+ray*0.151,0.021,0.012,TRIM)
	m.box(Vector3(0,0.61,0.16),Vector3(0.17,0.19,0.56),BLACK)
	m.beam(Vector3(0,0.7,-0.01),Vector3(0,0.84,0.015),0.012,0.012,TRIM)
	m.cylinder(Vector3(0,0.85,0.015),Vector3.UP,0.04,0.025,0.022,BLACK,12)
