extends RefCounted
## Shared CPU/render asphalt mesh. This is a triangulated heightfield, not
## extra collision shapes: the suspension samples the very same triangles.
const Profile = preload("profile.gd")
const Scenic = preload("scenic.gd")
const COLUMNS := 10

static func width_for(track: int) -> float:
	return 3.45 if track==Profile.JAPAN else Profile.WIDTH


static func column_x(track: int,j: int) -> float:
	return width_for(track)*(2.0*float(j)/COLUMNS-1.0)


static func vertex_offset(track: int,variant: int,d: float,x: float) -> float:
	var u := clampf(x/width_for(track),-1.0,1.0)
	var edge := 1.0-absf(u)
	# A drainage crown meets the nominal road edge exactly. Variation fades
	# across recycled template joins; no discontinuities or random samples.
	var crown: float=[0.045,0.052,0.030][track]
	var amp: float=[0.032,0.023,0.019][track]
	var fade := smoothstep(0.0,8.0,minf(d,Profile.SPAN-d))
	var camber := 0.019*sin(d*0.075+variant*0.93)*u*edge
	var rough := amp*(0.61*sin(d*0.71+u*3.7+variant*1.61)+0.27*sin(d*1.41-u*5.3+variant))*edge
	var bridge_hump := 0.0
	if Scenic.bridge(track,variant):
		var in_dist := absf(d-Scenic.DECK_IN)
		var out_dist := absf(d-Scenic.DECK_OUT)
		bridge_hump=0.035*(1.0-smoothstep(0.0,4.0,minf(in_dist,out_dist)))*edge
	return crown*edge + fade*(camber+rough+bridge_hump)


static func local_offset(track: int,variant: int,d: float,x: float) -> float:
	var w := width_for(track)
	if absf(x)>=w: return 0.0
	var col := (x+w)*COLUMNS/(2.0*w)
	var j := mini(COLUMNS-1,floori(col))
	var a := col-j
	var row := clampf(d,0.0,Profile.SPAN)/Profile.STEP
	var i := mini(Profile.SPAN/Profile.STEP-1,floori(row))
	var b := row-i
	var x0 := column_x(track,j)
	var x1 := column_x(track,j+1)
	var d0 := float(i*Profile.STEP)
	var d1 := d0+Profile.STEP
	var h00 := vertex_offset(track,variant,d0,x0)
	var h11 := vertex_offset(track,variant,d1,x1)
	# Triangles use (00,11,10) and (00,01,11), NOT bilinear interpolation.
	if a>=b:
		var h10 := vertex_offset(track,variant,d0,x1)
		return h00*(1.0-a)+h10*(a-b)+h11*b
	var h01 := vertex_offset(track,variant,d1,x0)
	return h00*(1.0-b)+h01*(b-a)+h11*a


static func offset_at(track: int,distance: float,lateral: float) -> float:
	var sector := Profile.sector(distance)
	return local_offset(track,Scenic.variant_for(sector,track),distance-sector*Profile.SPAN,lateral)


static func centre_at(track: int,distance: float) -> float:
	# Actual rendered center is a STEP-spaced chord of the cubic, as for y.
	var sector := Profile.sector(distance)
	var row := (distance-sector*Profile.SPAN)/Profile.STEP
	var i := floorf(row)
	var coefficients := Profile.coefficients(sector,0,track)
	var scale := float(Profile.STEP)/Profile.SPAN
	return lerpf(Profile.sample(coefficients,i*scale),Profile.sample(coefficients,(i+1.0)*scale),row-i)


static func append_mesh(batch: RefCounted,track: int,variant: int) -> void:
	# Indexed grid: 561 vertices and 1000 triangles per reusable road template.
	var stride := COLUMNS+1
	var base: int=batch.verts.size()
	var rows := Profile.SPAN/Profile.STEP
	for i in rows+1:
		var d := float(i*Profile.STEP)
		for j in stride:
			var x := column_x(track,j)
			var h := vertex_offset(track,variant,d,x)
			var l := column_x(track,maxi(0,j-1))
			var r := column_x(track,mini(COLUMNS,j+1))
			var prior := maxf(0.0,d-Profile.STEP)
			var next := minf(Profile.SPAN,d+Profile.STEP)
			var dx := (vertex_offset(track,variant,d,r)-vertex_offset(track,variant,d,l))/maxf(0.001,r-l)
			var dz := (vertex_offset(track,variant,prior,x)-vertex_offset(track,variant,next,x))/maxf(0.001,next-prior)
			var n := Vector3(-dx,1.0,-dz).normalized()
			batch.verts.append(Vector3(x,h,-d))
			batch.normals.append(n)
			batch.colours.append(Color.WHITE)
			if i>0 and j>0:
				var k := base+i*stride+j
				batch.indices.append_array([k-stride-1,k,k-stride,k-stride-1,k-1,k])
