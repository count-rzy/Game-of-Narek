extends RefCounted
## A single contiguous DEM landscape per route, with real fine-scale residual
## normals and physical roughness baked offline. No terrain downloads at runtime.
const Data = preload("dem_heights.gd")
const XMIN := -850.0
const XMAX := 850.0
const DMIN := -120.0
const DMAX := 1100.0

static func _height(raw: PackedByteArray, x: int, z: int) -> float:
	return float(raw.decode_s16(2*(z*Data.WIDTH+x)))*0.01

static func build(parent: Node3D, winter: bool) -> MeshInstance3D:
	var raw := Marshalls.base64_to_raw(Data.WINTER if winter else Data.ALPINE)
	assert(raw.size()==Data.WIDTH*Data.HEIGHT*2)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var dx := (XMAX-XMIN)/(Data.WIDTH-1)
	var dz := (DMAX-DMIN)/(Data.HEIGHT-1)
	for row in Data.HEIGHT:
		var v := float(row)/(Data.HEIGHT-1)
		var d := lerpf(DMIN,DMAX,v)
		for col in Data.WIDTH:
			var u := float(col)/(Data.WIDTH-1)
			var x := lerpf(XMIN,XMAX,u)
			var h := _height(raw,col,row)
			var l := maxi(0,col-1)
			var r := mini(Data.WIDTH-1,col+1)
			var a := maxi(0,row-1)
			var b := mini(Data.HEIGHT-1,row+1)
			var hx := (_height(raw,r,row)-_height(raw,l,row))/(dx*(r-l))
			var hz := (_height(raw,col,b)-_height(raw,col,a))/(dz*(b-a))
			var n := Vector3(-hx,1.0,hz).normalized()
			var t := Vector3(1.0,hx,0.0).normalized()
			verts.append(Vector3(x,h,-d))
			normals.append(n)
			tangents.append_array([t.x,t.y,t.z,1.0])
			uv.append(Vector2(u,v))
			colors.append(Color.WHITE)
			if row>0 and col>0:
				var k := row*Data.WIDTH+col
				indices.append_array([k-Data.WIDTH-1,k,k-1,k-Data.WIDTH-1,k-Data.WIDTH,k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TANGENT]=tangents
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture=preload("../art/terrain/dolomite_winter_albedo.jpg") if winter else preload("../art/terrain/dolomite_alpine_albedo.jpg")
	mat.normal_enabled=true
	mat.normal_texture=preload("../art/terrain/dolomite_winter_normal.jpg") if winter else preload("../art/terrain/dolomite_alpine_normal.jpg")
	mat.normal_scale=0.65
	mat.roughness=1.0
	mat.roughness_texture=preload("../art/terrain/dolomite_winter_rough.jpg") if winter else preload("../art/terrain/dolomite_alpine_rough.jpg")
	mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.metallic=0.0
	mat.metallic_specular=0.0
	# Rock and powder snow are diffuse; avoid a large artificial sun glint.
	mat.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var node := MeshInstance3D.new()
	node.name="ActualDolomitesSnow" if winter else "ActualDolomites"
	node.mesh=mesh
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

