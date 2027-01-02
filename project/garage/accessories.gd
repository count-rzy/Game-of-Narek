extends RefCounted
const Batch = preload("../art/mesh_builder.gd")
const DARK := Color("181b20")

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
