extends RefCounted
## Original 1970s grand-touring coupe. Indexed coachwork, continuous swept
## end caps and a genuinely curved greenhouse. Chassis hardpoints unchanged.
const Coach = preload("coachwork.gd")
const BLACK := Color("191b20")
const TRIM := Color("9c9e99")
const GLASS := Color("27343c")
const PROFILE := [
	Vector3(0.76,0.755,-2.28),Vector3(0.83,0.817,-2.17),
	Vector3(0.88,0.876,-1.88),Vector3(0.91,0.912,-1.53),
	Vector3(0.923,0.925,-1.39),Vector3(0.879,0.899,-0.80),
	Vector3(0.834,0.865,-0.23),Vector3(0.851,0.880,0.47),
	Vector3(0.911,0.944,0.92),Vector3(0.946,0.985,1.39),
	Vector3(0.922,0.954,1.72),Vector3(0.856,0.898,1.98),
	Vector3(0.765,0.841,2.20)]
const SIDE_ROWS := 10
const TOP_ROWS := 12
const ARCH_RADIUS := 0.432
const ARCH_BLEND := 0.500
const ARCH_LENGTH := 0.457
const LINER := Color(0.041,0.048,0.056,0.42) # dedicated unlit-in-shadow rubberized undercoat role

static func profile(z: float) -> Vector3:
	for i in range(1,PROFILE.size()):
		if z<=PROFILE[i].z:
			var a: Vector3=PROFILE[i-1]
			var b: Vector3=PROFILE[i]
			var pre: Vector3=PROFILE[maxi(0,i-2)]
			var post: Vector3=PROFILE[mini(PROFILE.size()-1,i+1)]
			var t:=clampf((z-a.z)/(b.z-a.z),0,1)
			var r:=a.cubic_interpolate(b,pre,post,t);r.z=z
			return r
	return PROFILE.back()

static func axle_distance(z: float) -> float:
	return minf(absf(z+1.39),absf(z-1.39))

static func half_width(z: float) -> float:
	return profile(z).x+0.055*(1.0-smoothstep(0.23,0.76,axle_distance(z)))

static func underside(z: float) -> float:
	var d:=axle_distance(z)
	var sill:=0.215+0.108*smoothstep(1.89,2.28,absf(z))
	var open:=1.0-smoothstep(ARCH_LENGTH,ARCH_BLEND,d)
	var arch:=0.348+ARCH_RADIUS*sqrt(maxf(0.0,1.0-pow(d/ARCH_LENGTH,2.0)))
	return lerpf(sill,arch,open)

static func side_point(z: float,t: float,side: float) -> Vector3:
	var p:=profile(z)
	var w:=half_width(z)
	var opening:=1.0-smoothstep(ARCH_LENGTH,ARCH_BLEND,axle_distance(z))
	# Pronounced wheel haunch and sill tuck, soft shoulder break instead of a
	# planar door slab. A small pressed crease catches a real specular highlight.
	var x:=w-0.122*pow(1.0-t,2.1)+0.018*sin(PI*t)+0.032*exp(-pow((t-0.72)/0.11,2.0))
	x+=opening*0.063*(1.0-t)
	return Vector3(side*x,lerpf(underside(z),p.y-0.105,t),z)

static func deck_y(z: float,x: float) -> float:
	var p:=profile(z)
	var w:=half_width(z)
	var circle:=sqrt(maxf(0.0,1.0-pow(clampf(absf(x)/w,0.0,1.0),2.0)))
	var hood: float=(1.0-smoothstep(-1.0,-0.69,z))*0.039*pow(circle,4.0)
	var rear: float=0.024*smoothstep(0.75,1.55,z)*(1.0-smoothstep(1.90,2.20,z))*circle*circle
	return p.y-0.105+0.105*circle+0.023*circle*circle+hood+rear

static func _section(z: float,side: float) -> PackedVector3Array:
	var row:=PackedVector3Array()
	for i in SIDE_ROWS+1: row.append(side_point(z,float(i)/SIDE_ROWS,side))
	var w:=half_width(z)
	for i in range(1,TOP_ROWS+1):
		var x:=w*cos(float(i)/TOP_ROWS*PI*0.5)
		row.append(Vector3(side*x,deck_y(z,x),z))
	return row

static func _grid(m: RefCounted, rows: Array[PackedVector3Array], tint: Color, side: float, open_cabin := false) -> void:
	var start: int=m.verts.size()
	var stride:=rows[0].size()
	for i in rows.size():
		for j in stride:
			var a:=rows[i][mini(j+1,stride-1)]-rows[i][maxi(j-1,0)]
			var b:=rows[mini(i+1,rows.size()-1)][j]-rows[maxi(i-1,0)][j]
			var n:=a.cross(b).normalized()*side
			# The centre seam has exactly vertical normal on the crown.
			if open_cabin and j==stride-1: n=Vector3(0,n.y,n.z).normalized()
			m.verts.append(rows[i][j]);m.normals.append(n);m.colours.append(tint)
			if i==0 or j==0: continue
			var z: float=(rows[i][j].z+rows[i-1][j].z)*0.5
			if open_cabin and j>SIDE_ROWS+4 and z> -0.81 and z<1.74: continue
			var k:=start+i*stride+j
			if side>0: m.indices.append_array([k-stride-1,k,k-stride,k-stride-1,k-1,k])
			else: m.indices.append_array([k-stride-1,k-stride,k,k-stride-1,k,k-1])

static func _end_cap(m: RefCounted,z: float,tint: Color) -> void:
	var edge:=_section(z,-1.0)
	var right:=_section(z,1.0)
	for j in range(right.size()-2,-1,-1): edge.append(right[j])
	# An inset crown of quads avoids a large triangulated flat bumper block.
	var centre:=Vector3(0,0.57,z+signf(z)*0.012)
	var rings: Array[PackedVector3Array]=[]
	for t: float in [0.0,0.32,0.70]:
		var r:=PackedVector3Array()
		for p in edge:
			var v:=p.lerp(centre,t)
			v.z+=signf(z)*0.018*sin(t*PI)
			r.append(v)
		rings.append(r)
	for i in edge.size():
		var j:=posmod(i+1,edge.size())
		for k in range(1,rings.size()):
			if z>0: m.face(rings[k-1][j],rings[k-1][i],rings[k][i],rings[k][j],tint)
			else: m.face(rings[k-1][i],rings[k-1][j],rings[k][j],rings[k][i],tint)
		if z>0: m.face(rings.back()[j],rings.back()[i],centre,centre,tint)
		else: m.face(rings.back()[i],rings.back()[j],centre,centre,tint)

static func bodywork(body: RefCounted,trim: RefCounted,color: Color) -> void:
	var zs: Array[float]=[]
	for i in 95: zs.append(lerpf(-2.28,2.20,float(i)/94.0))
	for axle: float in [-1.39,1.39]:
		for i in 33: zs.append(axle-ARCH_LENGTH*cos(PI*i/32.0))
	# Explicit close/end stations round the bonnet and tail in plan.
	for z: float in [-2.23,-2.18,-2.12,-0.81,1.74,2.05,2.12,2.17]: zs.append(z)
	zs.sort()
	for side: float in [-1,1]:
		var rows: Array[PackedVector3Array]=[]
		var old:=-100.0
		for z in zs:
			if z-old<0.00001: continue
			var row:=_section(z,side)
			if not rows.is_empty():
				var previous: PackedVector3Array=rows.back()
				var inset:=Vector3.LEFT*side*0.21
				if minf(axle_distance(z),axle_distance(old))<ARCH_BLEND:
					# A separate deep wheel-well liner behind the tread. Its roof
					# curves upward from the exterior flange, and its back wall
					# prevents the open arch showing through the cabin.
					var inner_a:=Vector3(side*0.47,previous[0].y+0.035,old)
					var inner_b:=Vector3(side*0.47,row[0].y+0.035,z)
					var outer_a:=previous[0]-Vector3.RIGHT*side*0.014
					var outer_b:=row[0]-Vector3.RIGHT*side*0.014
					trim.face(outer_a,outer_b,inner_b,inner_a,LINER)
					trim.face(inner_a,inner_b,Vector3(side*0.47,0.165,z),Vector3(side*0.47,0.165,old),LINER)
				else:
					trim.face(previous[0],row[0],row[0]+inset,previous[0]+inset,BLACK)
				if minf(axle_distance(z),axle_distance(old))<ARCH_BLEND:
					# Pressed wheel-arch flange: continuous painted rim, turned inner lip.
					var reach_a:=1.0-smoothstep(ARCH_LENGTH-0.010,ARCH_BLEND,axle_distance(old))
					var reach_b:=1.0-smoothstep(ARCH_LENGTH-0.010,ARCH_BLEND,axle_distance(z))
					var a0:=previous[0]+Vector3.RIGHT*side*0.004
					var b0:=row[0]+Vector3.RIGHT*side*0.004
					var a1:=side_point(old,0.085,side)+Vector3.RIGHT*side*(0.023*reach_a+0.004)
					var b1:=side_point(z,0.085,side)+Vector3.RIGHT*side*(0.023*reach_b+0.004)
					var a2:=side_point(old,0.25,side)+Vector3.RIGHT*side*0.002
					var b2:=side_point(z,0.25,side)+Vector3.RIGHT*side*0.002
					if side>0:
						body.face(a0,a1,b1,b0,color)
						body.face(a1,a2,b2,b1,color)
						trim.face(a0,b0,b0+inset*0.12-Vector3.UP*0.006,a0+inset*0.12-Vector3.UP*0.006,BLACK)
					else:
						body.face(a0,b0,b1,a1,color)
						body.face(a1,b1,b2,a2,color)
						trim.face(a0,a0+inset*0.12-Vector3.UP*0.006,b0+inset*0.12-Vector3.UP*0.006,b0,BLACK)
			rows.append(row);old=z
		_grid(body,rows,color,side,true)
		# Thin door gaps are traced precisely onto the curved skin.
		var seam:=PackedVector3Array()
		for i in 13:
			var t:=lerpf(0.98,0.10,i/12.0)
			seam.append(side_point(-0.73-0.035*t,t,side)+Vector3.RIGHT*side*0.005)
		for i in 19:
			var z:=lerpf(-0.73,0.68,i/18.0)
			seam.append(side_point(z,0.10,side)+Vector3.RIGHT*side*0.005)
		for i in 13:
			var t:=lerpf(0.10,0.98,i/12.0)
			seam.append(side_point(0.68+0.06*t,t,side)+Vector3.RIGHT*side*0.005)
		for i in range(1,seam.size()): trim.beam(seam[i-1],seam[i],0.005,0.005,BLACK)
		# Slim stainless rocker molding and a sensible, tight bonnet seam.
		for i in 20:
			var z0:=lerpf(-0.93,0.87,i/20.0);var z1:=lerpf(-0.93,0.87,(i+1)/20.0)
			trim.beam(side_point(z0,0.025,side)+Vector3.RIGHT*side*0.006,side_point(z1,0.025,side)+Vector3.RIGHT*side*0.006,0.012,0.015,TRIM)
		for i in 24:
			var z0:=lerpf(-2.15,-0.82,i/24.0);var z1:=lerpf(-2.15,-0.82,(i+1)/24.0)
			var x0:=minf(0.62,half_width(z0)*0.78);var x1:=minf(0.62,half_width(z1)*0.78)
			trim.beam(Vector3(side*x0,deck_y(z0,x0)+0.0035,z0),Vector3(side*x1,deck_y(z1,x1)+0.0035,z1),0.005,0.004,BLACK)
		for i in 18:
			var z0:=lerpf(1.73,2.12,i/18.0);var z1:=lerpf(1.73,2.12,(i+1)/18.0)
			var x0:=half_width(z0)*0.75;var x1:=half_width(z1)*0.75
			trim.beam(Vector3(side*x0,deck_y(z0,x0)+0.003,z0),Vector3(side*x1,deck_y(z1,x1)+0.003,z1),0.004,0.004,BLACK)
		for j in 8:
			var x:=side*(0.08+j*0.044)
			trim.beam(Vector3(x,deck_y(-0.89,x)+0.004,-0.89),Vector3(x,deck_y(-0.81,x)+0.004,-0.81),0.010,0.005,BLACK)
		var filler:=side_point(0.93,0.69,side)
		Coach.panel(trim,filler+Vector3.RIGHT*side*0.005,Vector2(0.125,0.107),0.019,0.009,BLACK,side)
		Coach.panel(body,filler+Vector3.RIGHT*side*0.011,Vector2(0.112,0.094),0.015,0.004,color,side)
	_end_cap(body,-2.28,color);_end_cap(body,2.20,color)
	trim.box(Vector3(0,0.265,0),Vector3(1.42,0.12,3.86),LINER)

static func _surface(m: RefCounted,metal: RefCounted,rows: Array,tint: Color,columns: int,mold: bool) -> void:
	var prev:=PackedVector3Array()
	for row: Vector4 in rows:
		var next:=PackedVector3Array()
		for j in columns+1:
			var u: float=-1.0+2.0*j/columns
			next.append(Vector3(row.z*u,row.y+row.w*(1.0-u*u),row.x))
		if not prev.is_empty():
			for j in columns: m.face(prev[j],next[j],next[j+1],prev[j+1],tint)
			if mold:
				for k in [0,columns]: metal.beam(prev[k],next[k],0.014,0.014,Color("b3bab8"))
		prev=next
	if mold:
		for edge: Vector4 in [rows.front(),rows.back()]:
			for j in columns:
				var u: float=-1.0+2.0*j/columns;var v: float=-1.0+2.0*(j+1)/columns
				metal.beam(Vector3(edge.z*u,edge.y+edge.w*(1-u*u),edge.x),Vector3(edge.z*v,edge.y+edge.w*(1-v*v),edge.x),0.016,0.014,Color("454e52"))

static func _pane_edge(z: float,side: float) -> Vector3:
	var base:=Vector3(side*0.754,deck_y(-0.85,0.754)+0.01,-0.85)
	var a:=Vector3(side*0.604,1.349,-0.11)
	var b:=Vector3(side*0.605,1.343,0.69)
	var c:=Vector3(side*0.797,deck_y(1.18,0.797)+0.008,1.18)
	if z<=-0.11:
		var t:=clampf((z+0.85)/0.74,0,1)
		return base.lerp(a,t)+Vector3.UP*0.018*sin(PI*t)
	if z<=0.69:
		var t:=clampf((z+0.11)/0.8,0,1)
		return a.lerp(b,t)+Vector3.UP*0.022*sin(PI*t)
	return b.lerp(c,clampf((z-0.69)/0.49,0,1))

static func canopy(body: RefCounted, trim: RefCounted, glass: RefCounted, color: Color) -> void:
	var front: Array=[];var roof: Array=[];var rear: Array=[]
	var base_y:=deck_y(-0.85,0.754)+0.010
	for i in 15:
		var t:=float(i)/14.0
		front.append(Vector4(lerpf(-0.85,-0.11,t),lerpf(base_y,1.349,t)+0.018*sin(PI*t),lerpf(0.754,0.604,t),lerpf(0.035,0.061,t)))
	for i in 19:
		var t:=float(i)/18.0
		roof.append(Vector4(lerpf(-0.11,0.69,t),lerpf(1.349,1.343,t)+0.022*sin(PI*t),0.604+0.014*sin(PI*t),0.061+0.008*sin(PI*t)))
	for i in 23:
		var t:=float(i)/22.0
		var z:=lerpf(0.69,1.77,t)
		var x:=lerpf(0.605,0.710,t)
		rear.append(Vector4(z,lerpf(1.343,deck_y(1.77,0.710)+0.014,t)+0.041*sin(PI*t),x,lerpf(0.061,0.027,t)))
	_surface(glass,trim,front,GLASS,24,true)
	_surface(body,trim,roof,color,24,false)
	_surface(glass,trim,rear,GLASS,24,true)
	for s: float in [-1,1]:
		# Curved side glass, a rubber gasket, bright belt trim and a thin
		# body-coloured A-pillar. The window is no longer a single flat quad.
		var prev:=PackedVector3Array()
		for i in 39:
			var z:=lerpf(-0.85,1.18,i/38.0)
			var top:=_pane_edge(z,s)
			var x:=half_width(z)*lerpf(0.86,0.84,smoothstep(0.4,1.18,z))
			if i==0: x=0.754
			if i==38: x=0.797
			var lower:=Vector3(x*s,deck_y(z,x)+0.008,z)
			var next:=PackedVector3Array()
			for j in 7:
				var t:=float(j)/6.0
				next.append(lower.lerp(top,t)+Vector3.RIGHT*s*0.017*sin(PI*t)*smoothstep(0.02,0.18,top.y-lower.y))
			if i>0:
				for j in 6:
					var dest: RefCounted=trim if z>0.47 and z<0.54 else glass
					var tint:=BLACK if dest==trim else GLASS
					if s>0: dest.face(prev[j],prev[j+1],next[j+1],next[j],tint)
					else: dest.face(prev[j],next[j],next[j+1],prev[j+1],tint)
				trim.beam(prev[0],next[0],0.012,0.012,TRIM)
				trim.beam(prev[6],next[6],0.012,0.012,Color("747d80"))
				if z<=-0.09: body.beam(prev[6],next[6],0.041,0.035,color)
			prev=next
		# Rounded sail panel and side shoulder connect to the real backlight.
		var last:=PackedVector3Array()
		for i in rear.size():
			var row: Vector4=rear[i]
			var inner:=Vector3(s*(row.z+0.010),row.y,row.x)
			var x:=half_width(row.x)*0.87
			var outer:=_pane_edge(row.x,s) if row.x<1.18 else Vector3(s*x,deck_y(row.x,x)+0.012,row.x)
			outer.z=row.x
			var current:=PackedVector3Array()
			for j in 7:
				var u:=float(j)/6.0
				current.append(inner.lerp(outer,u)+Vector3.UP*0.022*sin(PI*u)*sin(PI*i/float(rear.size()-1)))
			if not last.is_empty():
				for j in 6:
					if s>0: body.face(last[j],current[j],current[j+1],last[j+1],color)
					else: body.face(last[j],last[j+1],current[j+1],current[j],color)
			last=current
		var handle:=side_point(0.48,0.81,s)
		Coach.panel(trim,handle+Vector3.RIGHT*s*0.012,Vector2(0.186,0.040),0.014,0.015,BLACK,s)
		trim.beam(handle+Vector3(s*0.026,0.005,-0.069),handle+Vector3(s*0.026,0.005,0.069),0.010,0.014,TRIM)
		# Period-correct small bullet mirror, curved housing rather than a plate.
		var mount:=Vector3(s*0.859,deck_y(-0.65,0.859)+0.04,-0.65)
		trim.beam(mount,mount+Vector3(s*0.128,0.105,-0.005),0.024,0.026,BLACK)
		var p:=mount+Vector3(s*0.140,0.118,-0.005)
		_ellipsoid(trim,p,Vector3(0.076,0.051,0.108),TRIM,16,8)
		Coach.panel(trim,p+Vector3.BACK*0.095,Vector2(0.137,0.076),0.028,0.006,Color("344c58"))
	for s: float in [-1,1]:
		trim.beam(Vector3(s*0.54,base_y+0.045,-0.835),Vector3(s*0.17,base_y+0.101,-0.70),0.008,0.009,BLACK)

static func _ellipsoid(m: RefCounted,p: Vector3,r: Vector3,c: Color,steps: int=16,rows: int=8,tilt: float=0.0) -> void:
	# Smooth elliptical parts use an indexed grid; no high-poly imported model.
	var start: int=m.verts.size()
	for j in rows+1:
		var lat: float=lerpf(-PI/2,PI/2,float(j)/rows)
		for i in range(steps+1):
			var a: float=TAU*float(i)/steps
			var unit:=Vector3(cos(lat)*cos(a),sin(lat),cos(lat)*sin(a))
			m.verts.append(p+(unit*r).rotated(Vector3.RIGHT,tilt))
			m.normals.append((unit/r).normalized().rotated(Vector3.RIGHT,tilt));m.colours.append(c)
			if j>0 and i>0:
				var k:=start+j*(steps+1)+i
				m.indices.append_array([k-steps-2,k-1,k,k-steps-2,k,k-steps-1])

static func interior(m: RefCounted) -> void:
	var leather:=Color("25282a");var seam:=Color("4b4840");var trim:=Color("858179")
	m.box(Vector3(0,0.43,0.14),Vector3(1.36,0.14,1.86),LINER)
	for side: float in [-1,1]:
		var x:=side*0.34
		m.box(Vector3(side*0.752,0.685,0.10),Vector3(0.027,0.31,1.63),leather)
		_ellipsoid(m,Vector3(x,0.57,0.31),Vector3(0.235,0.086,0.285),leather,18,8)
		_ellipsoid(m,Vector3(x,0.81,0.62),Vector3(0.225,0.292,0.085),leather,18,10,-0.22)
		_ellipsoid(m,Vector3(x,1.086,0.69),Vector3(0.125,0.092,0.060),leather,14,8,-0.22)
		for s: float in [-1,1]:
			_ellipsoid(m,Vector3(x+s*0.175,0.78,0.575),Vector3(0.065,0.208,0.065),Color("383739"),12,8,-0.22)
		for j in 6:
			m.beam(Vector3(x-0.135,0.653+j*0.057,0.535+j*0.013),Vector3(x+0.135,0.653+j*0.057,0.535+j*0.013),0.003,0.003,seam)
	# Parcel shelf closes the empty volume below the rear window; rear speakers.
	m.box(Vector3(0,0.900,1.19),Vector3(1.30,0.052,0.77),Color("25292a"))
	for x in [-0.43,0.43]:
		m.cylinder(Vector3(x,0.932,1.23),Vector3.UP,0.008,0.080,0.080,BLACK,24)
		m.cylinder(Vector3(x,0.938,1.23),Vector3.UP,0.005,0.068,0.068,Color("48494a"),24)
	_ellipsoid(m,Vector3(0,0.855,-0.61),Vector3(0.653,0.103,0.155),BLACK,24,10)
	for x: float in [-0.49,-0.31]:
		m.cylinder(Vector3(x,0.875,-0.456),Vector3.BACK,0.018,0.064,0.064,trim,24)
		m.cylinder(Vector3(x,0.875,-0.442),Vector3.BACK,0.005,0.054,0.054,Color("121619"),24)
		m.beam(Vector3(x,0.875,-0.437),Vector3(x+0.025,0.902,-0.437),0.004,0.004,Color("cfaa6d"))
	var wheel:=Vector3(-0.37,0.931,-0.225)
	var axis:=Vector3(0,0.37,0.93).normalized()
	Coach.ring(m,wheel,axis,0.146,0.170,0.019,BLACK,40)
	Coach.ring(m,wheel+axis*0.019,axis,0.146,0.170,-0.019,leather,40)
	m.cylinder(wheel,axis,0.038,0.046,0.042,BLACK,16)
	for i in 3:
		var ray:=Vector3.RIGHT.rotated(axis,TAU*i/3)
		m.beam(wheel+ray*0.04,wheel+ray*0.151,0.014,0.010,trim)
	m.box(Vector3(0,0.61,0.16),Vector3(0.17,0.19,0.56),BLACK)
	m.beam(Vector3(0,0.7,-0.01),Vector3(0,0.84,0.015),0.012,0.012,trim)
	_ellipsoid(m,Vector3(0,0.854,0.015),Vector3(0.026,0.025,0.028),BLACK,12,6)
