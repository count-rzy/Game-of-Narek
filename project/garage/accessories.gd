extends RefCounted
const Batch = preload("../art/mesh_builder.gd")
const Coach = preload("../art/coachwork.gd")
const DARK := Color("181b20")
const METAL := Color("929ba6")

## Swap only the actual alloy; GLB tyre, rotor and caliper are never replaced.
## All three choices share the same 0.262 m bead radius and 0.137 m envelope.
static func rim(kind: int,s: float) -> ArrayMesh:
	var m:=Batch.new()
	var axis:=Vector3.RIGHT*s
	var spokes:=6 if kind==1 else 10
	var alloy:=Color("b9864e") if kind==1 else Color("d0dce5")
	Coach._revolve(m,axis,[Vector2(-0.111,0.244),Vector2(-0.107,0.259),Vector2(0.103,0.259),Vector2(0.127,0.260),Vector2(0.137,0.254),Vector2(0.137,0.241),Vector2(0.113,0.235),Vector2(-0.111,0.244)],alloy,48)
	var hub:=axis*0.112
	Coach.ring(m,hub+axis*0.016,axis,0.238,0.253,0.003,METAL,48)
	for i in spokes:
		var ray:=Vector3.UP.rotated(axis,TAU*i/spokes)
		var cross:=axis.cross(ray)
		var root:=hub+ray*0.055
		var end:=axis*0.122+ray.rotated(axis,0.06)*0.240
		if kind==1:
			m.face(root-cross*0.028,root+cross*0.028,end+cross*0.023,end-cross*0.023,alloy)
			m.beam(root-axis*0.009,end-axis*0.009,0.022,0.04,alloy)
		else:
			m.beam(root-cross*0.013,end-cross*0.026,0.017,0.017,alloy)
			m.beam(root+cross*0.013,end+cross*0.026,0.017,0.017,alloy)
	m.cylinder(hub,axis,0.034,0.072,0.067,alloy,32)
	m.cylinder(hub+axis*0.017,axis,0.008,0.035,0.035,DARK,24)
	for j in 5:
		var v:=Vector3.UP.rotated(axis,TAU*j/5.0)
		m.cylinder(hub+axis*0.018+v*0.048,axis,0.010,0.009,0.009,METAL,8)
	m.smooth_normals(0.86)
	return m.to_mesh()

# Closed sculpted skin (each ring runs around the section), not floating
# triangular plates. The track wing has a section with real thickness.
static func loft(m: RefCounted,rings: Array,tint: Color) -> void:
	for k in range(1,rings.size()):
		var a: PackedVector3Array=rings[k-1]
		var b: PackedVector3Array=rings[k]
		for j in a.size():
			var n: int=(j+1)%a.size()
			m.face(a[j],a[n],b[n],b[j],tint)
	for idx in [0,rings.size()-1]:
		var ring: PackedVector3Array=rings[idx]
		var centre:=Vector3.ZERO
		for p in ring: centre+=p
		centre/=ring.size()
		for j in ring.size():
			m.face(centre,ring[j],ring[(j+1)%ring.size()],centre,tint)

static func kit(kind: int) -> ArrayMesh:
	var m:=Batch.new()
	var track:=kind==2
	# Splitter follows the actual rounded lower nose. Side ends terminate
	# well inside the front bumper; no box crosses the wheel openings.
	var rings: Array=[]
	for i in 31:
		var x:=lerpf(-0.745,0.745,i/30.0)
		var u:=absf(x)/0.745
		var z:=-2.327+0.170*pow(u,2.25)
		var y:=0.174+0.027*u*u
		var reach:=0.068 if track else 0.031
		rings.append(PackedVector3Array([Vector3(x,y+0.020,z+0.13),Vector3(x,y+0.016,z-reach*0.76),Vector3(x,y+0.003,z-reach),Vector3(x,y-0.013,z-reach*0.7),Vector3(x,y-0.016,z+0.11)]))
	loft(m,rings,DARK)
	for side: float in [-1,1]:
		rings=[]
		for i in 25:
			var z:=lerpf(-0.79,0.80,i/24.0)
			var taper:=smoothstep(0.0,0.18,minf(z+0.79,0.80-z))
			var x:=side*(0.819+0.065*pow(absf(z)/0.80,1.8))
			var offset:=0.028*taper if track else 0.018*taper
			rings.append(PackedVector3Array([Vector3(x-side*0.08,0.211,z),Vector3(x+side*offset,0.196,z),Vector3(x+side*offset*0.75,0.178,z),Vector3(x-side*0.077,0.181,z)]))
		loft(m,rings,DARK)
	if track:
		# Two short pedestals land directly on the actual trunk. A narrow
		# inverted aerofoil replaces the old absurd 1.9 m floating plate.
		for side: float in [-1,1]:
			var foot:=Vector3(side*0.48,0.830,1.96)
			var crest:=Vector3(side*0.54,1.105,2.08)
			m.box(foot,Vector3(0.092,0.035,0.112),DARK)
			m.beam(foot,crest,0.036,0.074,DARK)
		rings=[]
		for i in 25:
			var x:=lerpf(-0.83,0.83,i/24.0)
			var y:=1.105-0.020*pow(absf(x)/0.83,2.0)
			var z:=2.070+0.028*pow(absf(x)/0.83,2.0)
			rings.append(PackedVector3Array([Vector3(x,y,z-0.106),Vector3(x,y+0.027,z-0.061),Vector3(x,y+0.034,z+0.035),Vector3(x,y+0.019,z+0.127),Vector3(x,y+0.001,z+0.135),Vector3(x,y-0.020,z-0.030)]))
		loft(m,rings,DARK)
		for side: float in [-1,1]:
			var x:=side*0.83
			var a:=Vector3(x,1.056,1.958)
			var b:=Vector3(x,1.164,1.985)
			var c:=Vector3(x,1.170,2.230)
			var d:=Vector3(x,1.052,2.196)
			loft(m,[PackedVector3Array([a,b,c,d]),PackedVector3Array([a+Vector3.RIGHT*side*0.014,b+Vector3.RIGHT*side*0.014,c+Vector3.RIGHT*side*0.014,d+Vector3.RIGHT*side*0.014])],DARK)
		# Fins continue the existing recessed diffuser, not a second slab.
		for x in [-0.335,-0.110,0.110,0.335]:
			m.beam(Vector3(x,0.203,2.18),Vector3(x,0.169,2.30),0.017,0.034,DARK)
	else:
		# Subtle Gurney flap rises just above the approved integrated ducktail.
		rings=[]
		for i in 25:
			var x:=lerpf(-0.68,0.68,i/24.0)
			var u:=absf(x)/0.68
			var z:=2.250-0.090*pow(u,2.0)
			var y:=0.869+0.015*u
			rings.append(PackedVector3Array([Vector3(x,y-0.013,z-0.035),Vector3(x,y+0.012,z-0.023),Vector3(x,y+0.033*(1.0-u*u)+0.006,z+0.020),Vector3(x,y-0.003,z+0.019)]))
		loft(m,rings,DARK)
	m.smooth_normals(0.75)
	return m.to_mesh()
