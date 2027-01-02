extends Node3D
## A reusable slot in the visible strip. Only references and uniforms change.
const Profile = preload("profile.gd")
const Asphalt = preload("asphalt.gdshader")
const Scenery = preload("scenery.gdshader")
var index := -9999
var variant := 0
var surfaces: Array[MeshInstance3D] = []
var paint := ShaderMaterial.new()
var ground := ShaderMaterial.new()
var petals: ShaderMaterial
var vegetation := ShaderMaterial.new()
var forest_floor := ShaderMaterial.new()
var reflections: ShaderMaterial
var lanterns := PackedVector3Array()
var materials: Array[ShaderMaterial] = []
var sign_label := Label3D.new()
var route: int


func _init(track := Profile.ALPINE, noise_map: Texture2D = null) -> void:
	route = track
	paint.shader = Scenery
	paint.set_shader_parameter("aggregate",preload("../art/terrain/asphalt_02_diff_1k.jpg"))
	ground.shader = Asphalt
	ground.set_shader_parameter("road_normal",preload("../art/terrain/asphalt_02_nor_gl_1k.jpg"))
	ground.set_shader_parameter("aggregate",preload("../art/terrain/asphalt_02_diff_1k.jpg"))
	vegetation.shader = preload("trees.gdshader")
	vegetation.set_shader_parameter("boughs",preload("../art/terrain/pine_bough_real.png"))
	vegetation.set_shader_parameter("bark",preload("../art/terrain/pine_bark_real.jpg"))
	vegetation.set_shader_parameter("crowns",preload("../art/terrain/pine_impostors.png"))
	forest_floor.shader = preload("terrain.gdshader")
	forest_floor.set_shader_parameter("stone_normal",preload("../art/terrain/rock_face_nor_gl_1k.jpg"))
	forest_floor.set_shader_parameter("soil",preload("../art/terrain/forest_floor_diff_1k.jpg"))
	forest_floor.set_shader_parameter("cliff",preload("../art/terrain/rock_face_diff_1k.jpg"))
	ground.set_shader_parameter("winter",route==Profile.WINTER)
	ground.set_shader_parameter("street",route==Profile.JAPAN)
	paint.set_shader_parameter("street",route==Profile.JAPAN)
	paint.set_shader_parameter("winter",route==Profile.WINTER)
	paint.set_shader_parameter("noise_map",noise_map)
	ground.set_shader_parameter("noise_map",noise_map)
	vegetation.set_shader_parameter("winter",route==Profile.WINTER)
	forest_floor.set_shader_parameter("winter",route==Profile.WINTER)
	forest_floor.set_shader_parameter("street",route==Profile.JAPAN)
	forest_floor.set_shader_parameter("noise_map",noise_map)
	for material in [paint, ground, forest_floor]:
		material.set_shader_parameter("surface_color",preload("../art/terrain/surface_color.jpg"))
		material.set_shader_parameter("surface_pbr",preload("../art/terrain/surface_pbr.png"))
	materials = [ground,paint,forest_floor,vegetation]
	var finishes := [ground,paint,forest_floor,vegetation,vegetation]
	if route==Profile.JAPAN:
		petals = ShaderMaterial.new()
		petals.shader = preload("sakura.gdshader")
		petals.set_shader_parameter("flowers",preload("../art/terrain/sakura.png"))
		materials.append(petals)
		finishes.append(petals)
	if route!=Profile.ALPINE and RenderingServer.get_current_rendering_method()!="gl_compatibility":
		reflections = ShaderMaterial.new()
		reflections.shader = preload("reflections.gdshader")
		reflections.set_shader_parameter("winter",route==Profile.WINTER)
		reflections.set_shader_parameter("noise_map",noise_map)
		reflections.set_shader_parameter("road_normal",ground.get_shader_parameter("road_normal"))
		reflections.render_priority = -8
		ground.next_pass = reflections
		materials.append(reflections)
	for i in finishes.size():
		var surface := MeshInstance3D.new()
		surface.name = ["Asphalt","Furniture","Verge","Trees","DistantTrees","Sakura"][i]
		surface.material_override = finishes[i]
		# The renderer culls before the vertex shader bends and lifts the strip.
		surface.extra_cull_margin = 2.0
		if i in [0,2,4]:
			surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i==1 and route==Profile.JAPAN:
			surface.visibility_range_end = 380.0
		if i==3:
			surface.visibility_range_end = 142.0
		if i==5:
			surface.visibility_range_end = 232.0
		if i==4:
			surface.visibility_range_begin = 142.0
			surface.visibility_range_end = 430.0
		add_child(surface)
		surfaces.append(surface)
	sign_label.pixel_size = 0.009
	sign_label.font_size = 56
	sign_label.outline_size = 0
	sign_label.visibility_range_end = 90
	sign_label.visible = route!=Profile.JAPAN
	add_child(sign_label)


func set_dampness(amount: float) -> void:
	paint.set_shader_parameter("dampness",amount)
	forest_floor.set_shader_parameter("dampness",amount)
	vegetation.set_shader_parameter("dampness",amount)
	if petals:
		petals.set_shader_parameter("dampness",amount)


func place_lanterns(positions: PackedVector3Array) -> void:
	lanterns.clear()
	var bend := Profile.coefficients(index,0,route)
	var rise := Profile.coefficients(index,1,route)
	for p in positions:
		# Two sides, three light sources per side at most in the 15 m pool.
		# Keep separation across the join with the next sector as well.
		if p.z> -2.5 or p.z< -Profile.SPAN+2.5:
			continue
		var covered := false
		for other in lanterns:
			var centre := Profile.sample(bend,-other.z/Profile.SPAN)
			if absf(other.z-p.z)<5.0 and (other.x-centre)*p.x>0.0:
				covered = true
				break
		if covered:
			continue
		var t := -p.z/Profile.SPAN
		lanterns.append(p+Vector3(Profile.sample(bend,t),Profile.sample(rise,t),0))


func assign(i: int, meshes: Array, scenic_variant := 0) -> void:
	index = i
	variant = scenic_variant
	var bend := Profile.coefficients(i,0,route)
	var rise := Profile.coefficients(i,1,route)
	for material in materials:
		material.set_shader_parameter("span",float(Profile.SPAN))
		material.set_shader_parameter("bend",bend)
		material.set_shader_parameter("rise",rise)
	for n in surfaces.size():
		var mesh: ArrayMesh = meshes[n]
		surfaces[n].mesh = mesh
		# Culling operates before shader deformation. A translated and lifted
		# spline can otherwise vanish at its real, much wider curved position.
		var bounds := mesh.get_aabb()
		var t0 := -bounds.end.z/Profile.SPAN
		var t1 := -bounds.position.z/Profile.SPAN
		var x_range := Profile.extrema(bend,t0,t1)
		var y_range := Profile.extrema(rise,t0,t1)
		bounds.position += Vector3(x_range.x,y_range.x,0)
		bounds.size += Vector3(x_range.y-x_range.x,y_range.y-y_range.x,0)
		surfaces[n].custom_aabb = bounds
	sign_label.text = ("%.1f км" % (maxi(i,0)*0.1)).replace(".",",")
	sign_label.font_size = clampi(230 / sign_label.text.length(),20,36)
	sign_label.position = Vector3(6.9+bend.x,1.65+rise.x,0.067)
