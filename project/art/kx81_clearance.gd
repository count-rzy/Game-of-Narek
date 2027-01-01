extends RefCounted
## Exact lateral ray intersections against the imported outer coachwork.
## Sparse 50 mm buckets keep regression sweeps cheap. The real arch openings
## remain gaps; no comparison to the superseded procedural Fastback profile.
const CELL := 0.05
var sides := [{},{}]

func _init(mesh: Mesh) -> void:
	var data := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	for i in range(0,indices.size(),3):
		var a: Vector3=verts[indices[i]]
		var b: Vector3=verts[indices[i+1]]
		var c: Vector3=verts[indices[i+2]]
		var avg: Vector3=(normals[indices[i]]+normals[indices[i+1]]+normals[indices[i+2]]).normalized()
		var side:=signf(a.x)
		if minf(absf(a.x),minf(absf(b.x),absf(c.x)))<0.70 or avg.x*side<0.75: continue
		if b.x*side<0.0 or c.x*side<0.0: continue
		var uv:=Vector2(b.y-a.y,b.z-a.z)
		var vv:=Vector2(c.y-a.y,c.z-a.z)
		var det:=uv.cross(vv)
		if absf(det)<0.0000001: continue
		var d: Dictionary=sides[0 if side<0.0 else 1]
		var triangle: Array=[a,uv,vv,(b.x-a.x),c.x-a.x,1.0/det]
		var y0:=floori(minf(a.y,minf(b.y,c.y))/CELL)
		var y1:=floori(maxf(a.y,maxf(b.y,c.y))/CELL)
		var z0:=floori(minf(a.z,minf(b.z,c.z))/CELL)
		var z1:=floori(maxf(a.z,maxf(b.z,c.z))/CELL)
		for j in range(y0,y1+1):
			for k in range(z0,z1+1):
				var key:=Vector2i(j,k)
				if not d.has(key): d[key]=[]
				d[key].append(triangle)

func panel_x(p: Vector3) -> float:
	var d: Dictionary=sides[0 if p.x<0.0 else 1]
	var triangles: Array=d.get(Vector2i(floori(p.y/CELL),floori(p.z/CELL)),[])
	var widest:=0.0
	for tri: Array in triangles:
		var a: Vector3=tri[0]
		var q:=Vector2(p.y-a.y,p.z-a.z)
		var u: float=q.cross(tri[2])*tri[5]
		var v: float=Vector2(tri[1]).cross(q)*tri[5]
		if u>=-0.0001 and v>=-0.0001 and u+v<=1.0001:
			widest=maxf(widest,absf(a.x+u*tri[3]+v*tri[4]))
	return widest
