extends RefCounted
## Photogrammetry-derived rock silhouettes, baked into the terrain batch.
const Data = preload("rock_scan_data.gd")

static func append(m: RefCounted,p: Vector3,radius: float,height: float,seed_value: int,tint: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	var source: Array = Data.MESHES[rng.randi_range(0,Data.MESHES.size()-1)]
	var rot := Basis(Vector3.UP,rng.randf()*TAU)
	var scale := Vector3(radius*rng.randf_range(0.80,1.10),height,radius*rng.randf_range(0.80,1.10))
	var base: int = m.verts.size()
	for i in source[0].size():
		var v: Vector3 = source[0][i]
		var n: Vector3 = source[1][i]
		m.verts.append(p+rot*(v*scale))
		m.normals.append((rot*(n/scale)).normalized())
		m.colours.append(tint)
	for i: int in source[2]:
		m.indices.append(base+i)
