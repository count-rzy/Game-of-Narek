extends RefCounted
## Original 1970s grand-touring coupe. Indexed coachwork, continuous swept
## end caps and a genuinely curved greenhouse. Chassis hardpoints unchanged.
const Coach = preload("coachwork.gd")
const BLACK := Color("191b20")
const TRIM := Color("9c9e99")
const GLASS := Color("27343c")
# A wider-shouldered, flatter-nosed classic grand tourer. The original
# axle stations, overall length and collision envelope are unchanged.
const PROFILE := [
	Vector3(0.808,0.837,-2.28),Vector3(0.862,0.876,-2.15),
	Vector3(0.904,0.930,-1.88),Vector3(0.928,0.956,-1.53),
	Vector3(0.937,0.966,-1.39),Vector3(0.899,0.942,-0.80),
	Vector3(0.858,0.927,-0.23),Vector3(0.871,0.941,0.47),
	Vector3(0.923,0.986,0.92),Vector3(0.952,1.005,1.39),
	Vector3(0.936,0.978,1.72),Vector3(0.890,0.929,1.98),
	Vector3(0.824,0.897,2.20)]
const SIDE_ROWS := 16
const SIDE_RING_T := [0.0,0.05,0.10,0.15,0.20,0.25,0.30,0.38,0.45,0.55,0.60,0.65,0.70,0.75,0.85,0.925,1.0]
const TOP_ROWS := 12
const ARCH_RADIUS := 0.421
const ARCH_BLEND := 0.493
const ARCH_LENGTH := 0.449
# The lower door pushes outward, the middle is pressed inward, and the
# precise upper ridge wraps continuously across the fenders. These are
# physical panel sections, not a line drawn onto a round cylinder.
const SIDE_SECTION := [
	Vector2(0.0,-0.096),Vector2(0.10,-0.074),Vector2(0.20,-0.027),
	Vector2(0.30,-0.025),Vector2(0.45,-0.053),Vector2(0.55,-0.049),
	Vector2(0.65,0.008),Vector2(0.70,0.020),Vector2(0.75,0.008),
	Vector2(0.85,-0.004),Vector2(1.0,0.0)]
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
	return profile(z).x+0.060*(1.0-smoothstep(0.20,0.70,axle_distance(z)))

static func underside(z: float) -> float:
	var d:=axle_distance(z)
	var sill:=0.213+0.105*smoothstep(1.89,2.28,absf(z))
	var open:=1.0-smoothstep(ARCH_LENGTH,ARCH_BLEND,d)
	var arch:=0.348+ARCH_RADIUS*sqrt(maxf(0.0,1.0-pow(d/ARCH_LENGTH,2.0)))
	return lerpf(sill,arch,open)

static func _side_offset(t: float) -> float:
	for i in range(1,SIDE_SECTION.size()):
		var a: Vector2=SIDE_SECTION[i-1]
		var b: Vector2=SIDE_SECTION[i]
		if t<=b.x:
			return lerpf(a.y,b.y,clampf((t-a.x)/(b.x-a.x),0.0,1.0))
	return 0.0

static func side_point(z: float,t: float,side: float) -> Vector3:
	var p:=profile(z)
	var w:=half_width(z)
	var opening:=1.0-smoothstep(ARCH_LENGTH,ARCH_BLEND,axle_distance(z))
	# The character line is sharper at the doors and fades across the
	# strongly rolled flare around each wheel opening.
	var pressed:=_side_offset(t)
	var flare:=0.056*pow(1.0-t,2.2)*opening
	var x:=w+pressed+flare
	return Vector3(side*x,lerpf(underside(z),p.y-0.105,t),z)

static func deck_y(z: float,x: float) -> float:
	var p:=profile(z)
	var w:=half_width(z)
	var u:=clampf(absf(x)/w,0.0,1.0)
	# Nearly flat bonnet / deck, then a controlled radius into the beltline.
	# Raised pressed ribs of the bonnet catch light without sculpting a bubble.
	var shoulder:=0.087*smoothstep(1.0,0.77,u)
	var crown:=0.018*(1.0-u*u)
	var hood_mask:=smoothstep(-2.24,-1.90,z)*(1.0-smoothstep(-1.16,-0.83,z))
	var spine:=0.015*hood_mask*exp(-pow((u-0.57)/0.15,2.0))
	var centre_press:=0.011*hood_mask*(1.0-smoothstep(0.48,0.61,u))
	return p.y-0.105+shoulder+crown+spine+centre_press

static func _section(z: float,side: float) -> PackedVector3Array:
	var row:=PackedVector3Array()
	for t: float in SIDE_RING_T: row.append(side_point(z,t,side))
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
			if open_cabin and j>SIDE_ROWS+5 and z> -0.855 and z<1.652: continue
			var k:=start+i*stride+j
			if side>0: m.indices.append_array([k-stride-1,k,k-stride,k-stride-1,k-1,k])
			else: m.indices.append_array([k-stride-1,k-stride,k,k-stride-1,k,k-1])

static func _recess(z: float,p: Vector3) -> Vector3:
	# Sculpt a true inset in the end panel for the dark grille/lamp fascia.
	# The painted hood edge, corners and full bumper remain forward of it.
	var low:=0.500 if z<0.0 else 0.592
	var high:=0.791 if z<0.0 else 0.831
	var mask:=smoothstep(low-0.022,low+0.013,p.y)*(1.0-smoothstep(high-0.010,high+0.025,p.y))
	mask*=1.0-smoothstep(0.756,0.807,absf(p.x))
	p.z-=signf(z)*0.059*mask
	return p


static func _end_cap(m: RefCounted,z: float,tint: Color) -> void:
	var edge:=_section(z,-1.0)
	var right:=_section(z,1.0)
	for j in range(right.size()-2,-1,-1): edge.append(right[j])
	var centre:=Vector3(0,0.62 if z<0.0 else 0.68,z+signf(z)*0.010)
	# A denser radial grid carries the real recessed fascia with beveled
	# shoulders. No separate flat plate intersects the painted end panel.
	var rings: Array[PackedVector3Array]=[]
	for t: float in [0.0,0.18,0.36,0.57,0.79,0.92]:
		var r:=PackedVector3Array()
		for p in edge:
			var v:=p.lerp(centre,t)
			v.z+=signf(z)*0.013*sin(t*PI)
			r.append(_recess(z,v))
		rings.append(r)
	centre=_recess(z,centre)
	for i in edge.size():
		var j:=posmod(i+1,edge.size())
		for k in range(1,rings.size()):
			if z>0: m.face(rings[k-1][j],rings[k-1][i],rings[k][i],rings[k][j],tint)
			else: m.face(rings[k-1][i],rings[k-1][j],rings[k][j],rings[k][i],tint)
		if z>0: m.face(rings.back()[j],rings.back()[i],centre,centre,tint)
		else: m.face(rings.back()[i],rings.back()[j],centre,centre,tint)

static func bodywork(body: RefCounted,trim: RefCounted,color: Color) -> void:
	var zs: Array[float]=[]
	for i in 81: zs.append(lerpf(-2.28,2.20,float(i)/80.0))
	for axle: float in [-1.39,1.39]:
		for i in 29: zs.append(axle-ARCH_LENGTH*cos(PI*i/28.0))
	# Explicit close/end stations round the bonnet and tail in plan.
	for z: float in [-2.23,-2.18,-2.12,-0.855,-0.89,1.652,1.70,2.05,2.12,2.17]: zs.append(z)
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
			seam.append(side_point(-0.73-0.035*t,t,side)+Vector3.RIGHT*side*0.0065)
		for i in 19:
			var z:=lerpf(-0.73,0.68,i/18.0)
			seam.append(side_point(z,0.10,side)+Vector3.RIGHT*side*0.0065)
		for i in 13:
			var t:=lerpf(0.10,0.98,i/12.0)
			seam.append(side_point(0.68+0.06*t,t,side)+Vector3.RIGHT*side*0.0065)
		for i in range(1,seam.size()): trim.beam(seam[i-1],seam[i],0.0048,0.0045,BLACK)
		# Thin trim follows the pressed rocker ridge; avoid chrome rails
		# sticking out below the swept door surface.
		for i in 24:
			var z0:=lerpf(-0.86,0.86,i/24.0);var z1:=lerpf(-0.86,0.86,(i+1)/24.0)
			trim.beam(side_point(z0,0.11,side)+Vector3.RIGHT*side*0.004,side_point(z1,0.11,side)+Vector3.RIGHT*side*0.004,0.008,0.008,Color("3a4145"))
		var hood_seam:=PackedVector3Array()
		for i in 30:
			var z:=lerpf(-2.13,-0.92,i/29.0)
			var x:=minf(0.665,half_width(z)*0.795)
			hood_seam.append(Vector3(side*x,deck_y(z,x)+0.005,z))
		for i in range(1,hood_seam.size()):
			trim.beam(hood_seam[i-1],hood_seam[i],0.0045,0.005,BLACK)
		for front: bool in [true,false]:
			var edge:=PackedVector3Array()
			for i in 17:
				var x:=lerpf(0.0,0.665,i/16.0)
				var z:=(-2.13+0.034*pow(x/0.665,2.0)) if front else (-0.92-0.023*pow(x/0.665,2.0))
				edge.append(Vector3(side*x,deck_y(z,x)+0.005,z))
			for i in range(1,edge.size()): trim.beam(edge[i-1],edge[i],0.0045,0.005,BLACK)
		for i in 20:
			var z0:=lerpf(1.71,2.11,i/20.0);var z1:=lerpf(1.71,2.11,(i+1)/20.0)
			var x0:=half_width(z0)*0.77;var x1:=half_width(z1)*0.77
			trim.beam(Vector3(side*x0,deck_y(z0,x0)+0.005,z0),Vector3(side*x1,deck_y(z1,x1)+0.005,z1),0.0045,0.0045,BLACK)
		for i in 14:
			var x0:=half_width(2.11)*0.77*i/14.0;var x1:=half_width(2.11)*0.77*(i+1)/14.0
			trim.beam(Vector3(side*x0,deck_y(2.11,x0)+0.005,2.11),Vector3(side*x1,deck_y(2.11,x1)+0.005,2.11),0.0045,0.0045,BLACK)
		for j in 8:
			var x:=side*(0.08+j*0.044)
			trim.beam(Vector3(x,deck_y(-0.89,x)+0.004,-0.89),Vector3(x,deck_y(-0.81,x)+0.004,-0.81),0.010,0.005,BLACK)
		var filler:=side_point(0.93,0.69,side)
		Coach.panel(trim,filler+Vector3.RIGHT*side*0.005,Vector2(0.125,0.107),0.019,0.009,BLACK,side)
		Coach.panel(body,filler+Vector3.RIGHT*side*0.011,Vector2(0.112,0.094),0.015,0.004,color,side)
	_end_cap(body,-2.28,color);_end_cap(body,2.20,color)
	trim.box(Vector3(0,0.265,0),Vector3(1.42,0.12,3.86),LINER)

static func _surface(m: RefCounted,metal: RefCounted,rows: Array,tint: Color,columns: int,mold: bool,deck_edge:=0) -> void:
	var prev:=PackedVector3Array()
	var first:=PackedVector3Array()
	for row: Vector4 in rows:
		var next:=PackedVector3Array()
		var deck_weight:=0.0
		if deck_edge!=0:
			var edge: Vector4=rows.front() if deck_edge<0 else rows.back()
			deck_weight=1.0-smoothstep(0.0,0.19,absf(row.x-edge.x))
		for j in columns+1:
			var u: float=-1.0+2.0*j/columns
			var x:=row.z*u
			var crown:=row.w*(1.0-u*u)
			# Preserve the rail at the edges while matching the actual
			# crowned sheet metal exactly at the windshield/backlight base.
			if deck_weight>0.0:
				crown=lerpf(crown,deck_y(row.x,x)-deck_y(row.x,row.z),deck_weight)
			next.append(Vector3(x,row.y+crown,row.x))
		if prev.is_empty(): first=next
		else:
			for j in columns: m.face(prev[j],next[j],next[j+1],prev[j+1],tint)
			if mold:
				for k in [0,columns]: metal.beam(prev[k],next[k],0.012,0.012,Color("545c5e"))
		prev=next
	if mold:
		for edge: PackedVector3Array in [first,prev]:
			for j in columns:
				metal.beam(edge[j],edge[j+1],0.012,0.011,Color("3c4649"))

# Every glazing and painted pillar uses the very same cabin rail. In the
# previous canopy the backlight and side rail had independent curves,
# leaving an absurd upright triangular sail behind the quarter window.
static func canopy_rows() -> Array:
	var front: Array=[];var roof: Array=[];var rear: Array=[]
	var start_z:=-0.89
	var start_x:=0.744
	var base_y:=deck_y(start_z,start_x)+0.008
	for i in 18:
		var t:=float(i)/17.0
		front.append(Vector4(lerpf(start_z,-0.16,t),lerpf(base_y,1.284,t)+0.015*sin(PI*t),lerpf(start_x,0.596,t),lerpf(0.026,0.062,t)))
	for i in 20:
		var t:=float(i)/19.0
		roof.append(Vector4(lerpf(-0.16,0.61,t),lerpf(1.284,1.279,t)+0.013*sin(PI*t),0.596+0.012*sin(PI*t),0.062+0.006*sin(PI*t)))
	var end_z:=1.70
	var end_x:=0.735
	for i in 26:
		var t:=float(i)/25.0
		rear.append(Vector4(lerpf(0.61,end_z,t),lerpf(1.279,deck_y(end_z,end_x)+0.006,t)+0.027*sin(PI*t),lerpf(0.596,end_x,t),lerpf(0.062,0.021,t)))
	return [front,roof,rear]


static func canopy(body: RefCounted, trim: RefCounted, glass: RefCounted, color: Color) -> void:
	var sections:=canopy_rows()
	var front: Array=sections[0];var roof: Array=sections[1];var rear: Array=sections[2]
	_surface(glass,trim,front,GLASS,24,true,-1)
	_surface(body,trim,roof,color,20,false)
	_surface(glass,trim,rear,GLASS,24,true,1)
	var rails: Array=front.duplicate()
	rails.append_array(roof.slice(1));rails.append_array(rear.slice(1))
	for s: float in [-1,1]:
		var prev:=PackedVector3Array()
		var prev_z:=-10.0
		for i in rails.size():
			var station: Vector4=rails[i]
			var z:=station.x
			var top:=Vector3(s*station.z,station.y,z)
			# Taper the bottom rail in X, never raise it away from the
			# metal deck as the cabin narrows. This closes both corners.
			var fade_start:=smoothstep(-0.89,-0.72,z)
			var fade_end:=1.0-smoothstep(1.49,1.70,z)
			var bx:=lerpf(station.z,half_width(z)*0.845,fade_start*fade_end)
			var lower:=Vector3(s*bx,deck_y(z,bx)-0.005,z)
			var next:=PackedVector3Array()
			for j in 9:
				var t:=float(j)/8.0
				var p:=lower.lerp(top,t)
				p.x+=s*0.009*sin(PI*t)*smoothstep(0.02,0.16,top.y-lower.y)
				next.append(p)
			if i>0:
				var mid:=(z+prev_z)*0.5
				# Front windscreen and rear glass share the top rail.
				# Paint the A pillar, slim roof/belt strips and integrated
				# C pillar directly in the side surface; no protruding wedges.
				for j in 8:
					var painted:=mid< -0.765 or mid>1.285 or j==0 or j==7
					var pillar:=mid>0.285 and mid<0.365
					var dest: RefCounted=body if painted else (trim if pillar else glass)
					var tint:=color if painted else (BLACK if pillar else GLASS)
					if s>0: dest.face(prev[j],prev[j+1],next[j+1],next[j],tint)
					else: dest.face(prev[j],next[j],next[j+1],prev[j+1],tint)
				if mid>=-0.765 and mid<=1.285:
					trim.beam(prev[1]+Vector3.RIGHT*s*0.003,next[1]+Vector3.RIGHT*s*0.003,0.008,0.009,Color("242c32"))
					trim.beam(prev[7]+Vector3.RIGHT*s*0.003,next[7]+Vector3.RIGHT*s*0.003,0.008,0.009,Color("242c32"))
				# A thin rolled roof edge remains physically joined with
				# both windscreen and side window, without floating bars.
				if mid>=-0.16 and mid<=0.61:
					body.beam(prev[8],next[8],0.019,0.019,color)
			prev=next;prev_z=z
		var handle:=side_point(0.50,0.76,s)
		Coach.panel(trim,handle+Vector3.RIGHT*s*0.010,Vector2(0.158,0.039),0.014,0.009,BLACK,s)
		trim.beam(handle+Vector3(s*0.019,0.003,-0.060),handle+Vector3(s*0.019,0.003,0.060),0.010,0.012,Color("989b97"))
		# Painted teardrop housing, a recessed glass inset and a small
		# matte pedestal give the mirrors a real attachment to the door.
		var mount_x:=half_width(-0.65)*0.95
		var mount:=Vector3(s*mount_x,deck_y(-0.65,mount_x)+0.018,-0.65)
		trim.beam(mount,mount+Vector3(s*0.093,0.088,-0.012),0.036,0.027,BLACK)
		var p:=mount+Vector3(s*0.122,0.105,-0.012)
		_ellipsoid(body,p,Vector3(0.074,0.049,0.100),color,16,8)
		Coach.panel(trim,p+Vector3.BACK*0.091,Vector2(0.134,0.075),0.024,0.006,BLACK)
		Coach.panel(trim,p+Vector3.BACK*0.098,Vector2(0.119,0.061),0.019,0.004,Color("566a72"))
	var base_y: float=front[0].y
	for s: float in [-1,1]:
		trim.beam(Vector3(s*0.54,base_y+0.039,-0.866),Vector3(s*0.15,base_y+0.083,-0.737),0.008,0.008,BLACK)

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
