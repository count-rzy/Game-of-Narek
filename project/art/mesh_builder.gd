extends RefCounted
## Bake static primitives into one vertex-coloured mesh per material and track sector.
var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colours := PackedColorArray()
var uvs := PackedVector2Array()
var indices := PackedInt32Array()


func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	var k := verts.size()
	verts.append_array([a,b,c,d])
	normals.append_array([n,n,n,n])
	colours.append_array([colour,colour,colour,colour])
	indices.append_array([k,k+2,k+1,k,k+3,k+2])


func box(p: Vector3, size: Vector3, colour: Color, basis := Basis.IDENTITY) -> void:
	var x := basis.x * size.x * 0.5
	var y := basis.y * size.y * 0.5
	var z := basis.z * size.z * 0.5
	face(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,colour)
	face(p+x-y-z,p-x-y-z,p-x+y-z,p+x+y-z,colour)
	face(p-x+y+z,p+x+y+z,p+x+y-z,p-x+y-z,colour)
	face(p-x-y-z,p+x-y-z,p+x-y+z,p-x-y+z,colour)
	face(p-x-y-z,p-x-y+z,p-x+y+z,p-x+y-z,colour)
	face(p+x-y+z,p+x-y-z,p+x+y-z,p+x+y+z,colour)


func beam(a: Vector3, b: Vector3, width: float, depth: float, colour: Color) -> void:
	var axis := (b-a).normalized()
	var up := Vector3.UP if absf(axis.y) < 0.98 else Vector3.FORWARD
	var side := axis.cross(up).normalized()
	box((a+b)*0.5,Vector3(width,depth,a.distance_to(b)),colour,Basis(side,side.cross(axis),-axis))


func cylinder(p: Vector3, axis: Vector3, height: float, r0: float, r1: float, colour: Color, sides := 12, cap := true) -> void:
	var x := axis.cross(Vector3.FORWARD if absf(axis.z)<0.9 else Vector3.UP).normalized()
	var y := axis.cross(x)
	var a := p-axis*height*0.5
	var b := p+axis*height*0.5
	var last := x
	for i in range(1,sides+1):
		var v := x.rotated(axis,TAU*i/sides)
		face(a+last*r0,a+v*r0,b+v*r1,b+last*r1,colour)
		if cap:
			face(b,b+last*r1,b+v*r1,b,colour)
			face(a,a+v*r0,a+last*r0,a,colour)
		last = v


static func paint(rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = rough
	mat.metallic = metal
	return mat


# Smooth only coplanar/adjacent loft faces; preserve hard creases, seams and
# unrelated panels. Called solely for the player body at construction.
func smooth_normals(limit := 0.86) -> void:
	var groups := {}
	for i in verts.size():
		var p := Vector3i(roundi(verts[i].x*10000),roundi(verts[i].y*10000),roundi(verts[i].z*10000))
		if not groups.has(p):
			groups[p] = PackedInt32Array()
		var ids: PackedInt32Array = groups[p]
		ids.append(i)
		groups[p] = ids
	var original := normals.duplicate()
	for ids: PackedInt32Array in groups.values():
		for i in ids:
			var n := Vector3.ZERO
			for j in ids:
				if original[i].dot(original[j]) >= limit:
					n += original[j]
			if n.length_squared()>0.0001:
				normals[i] = n.normalized()


func to_mesh() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colours
	if not uvs.is_empty():
		data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh


func bake(parent: Node3D, label: String, material: Material = null, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = to_mesh()
	node.material_override = material if material else paint()
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
