extends Node3D
## A reusable slot in the visible strip. Only references and uniforms change.
const Profile = preload("profile.gd")
const Asphalt = preload("asphalt.gdshader")
const Scenery = preload("scenery.gdshader")
var index := -9999
var surfaces: Array[MeshInstance3D] = []
var paint := ShaderMaterial.new()
var ground := ShaderMaterial.new()
var vegetation := ShaderMaterial.new()
var forest_floor := ShaderMaterial.new()
var sign_label := Label3D.new()


func _init() -> void:
	paint.shader = Scenery
	paint.set_shader_parameter("aggregate",preload("../art/terrain/asphalt_02_diff_1k.jpg"))
	ground.shader = Asphalt
	ground.set_shader_parameter("road_normal",preload("../art/terrain/asphalt_02_nor_gl_1k.jpg"))
	ground.set_shader_parameter("aggregate",preload("../art/terrain/asphalt_02_diff_1k.jpg"))
	vegetation.shader = preload("trees.gdshader")
	vegetation.set_shader_parameter("crowns",preload("../art/terrain/conifers.png"))
	forest_floor.shader = preload("terrain.gdshader")
	forest_floor.set_shader_parameter("stone_normal",preload("../art/terrain/rock_face_nor_gl_1k.jpg"))
	forest_floor.set_shader_parameter("soil",preload("../art/terrain/forest_floor_diff_1k.jpg"))
	forest_floor.set_shader_parameter("cliff",preload("../art/terrain/rock_face_diff_1k.jpg"))
	for i in 5:
		var surface := MeshInstance3D.new()
		surface.name = ["Asphalt","Furniture","Verge","Trees","DistantTrees"][i]
		surface.material_override = [ground,paint,forest_floor,vegetation,vegetation][i]
		# The renderer culls before the vertex shader bends and lifts the strip.
		surface.extra_cull_margin = 16.0
		if i in [0,2,4]:
			surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i==3:
			surface.visibility_range_end = 142.0
		if i==4:
			surface.visibility_range_begin = 142.0
			surface.visibility_range_end = 430.0
		add_child(surface)
		surfaces.append(surface)
	sign_label.pixel_size = 0.009
	sign_label.font_size = 56
	sign_label.outline_size = 0
	sign_label.visibility_range_end = 90
	add_child(sign_label)


func assign(i: int, meshes: Array) -> void:
	index = i
	var bend := Profile.coefficients(i,0)
	var rise := Profile.coefficients(i,1)
	for material in [paint,ground,vegetation,forest_floor]:
		material.set_shader_parameter("span",float(Profile.SPAN))
		material.set_shader_parameter("bend",bend)
		material.set_shader_parameter("rise",rise)
	for n in surfaces.size():
		surfaces[n].mesh = meshes[n]
	sign_label.text = "%.1f" % (i*0.1) if i>0 else "N"
	sign_label.font_size = clampi(310 / sign_label.text.length(),24,56)
	sign_label.position = Vector3(6.9+bend.x,1.65+rise.x,0.054)
