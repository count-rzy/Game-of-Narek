extends Node3D
## A reusable slot in the visible strip. Only references and uniforms change.
const Profile = preload("profile.gd")
const Asphalt = preload("asphalt.gdshader")
const Scenery = preload("scenery.gdshader")
var index := -9999
var surfaces: Array[MeshInstance3D] = []
var paint := ShaderMaterial.new()
var ground := ShaderMaterial.new()
var sign_label := Label3D.new()


func _init() -> void:
	paint.shader = Scenery
	ground.shader = Asphalt
	for i in 5:
		var surface := MeshInstance3D.new()
		surface.name = ["Asphalt","Furniture","Verge","Trees","DistantTrees"][i]
		surface.material_override = ground if i==0 else paint
		# The renderer culls before the vertex shader bends and lifts the strip.
		surface.extra_cull_margin = 16.0
		if i in [0,2,4]:
			surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i==3:
			surface.visibility_range_end = 190.0
		if i==4:
			surface.visibility_range_begin = 190.0
			surface.visibility_range_end = 562.0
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
	for material in [paint,ground]:
		material.set_shader_parameter("span",float(Profile.SPAN))
		material.set_shader_parameter("bend",bend)
		material.set_shader_parameter("rise",rise)
	for n in surfaces.size():
		surfaces[n].mesh = meshes[n]
	sign_label.text = "%.1f" % (i*0.1) if i>0 else "N"
	sign_label.font_size = clampi(310 / sign_label.text.length(),24,56)
	sign_label.position = Vector3(6.9+bend.x,1.65+rise.x,0.054)
