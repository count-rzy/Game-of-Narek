extends Node3D
## The workshop has its own lighting and camera. The coupe itself is shared.
const Bay = preload("bay.gd")
var camera := Camera3D.new()
var floor_material: ShaderMaterial
var angle := -0.94
var zoom := false
var lift := 0.0
var size := Vector2(1280,720)
var centre_x := 425.0
var half_bay := 425.0


func _ready() -> void:
	add_child(camera)
	camera.near = 0.15
	camera.far = 26
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("141c26")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("bdcbd7")
	camera.environment.ambient_light_energy = 0.32
	camera.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	floor_material = Bay.new().build(self)
	# A single spot shadow map covers the coupe.
	var key := SpotLight3D.new()
	add_child(key)
	key.position = Vector3(-1.88,4.06,1.4)
	key.look_at(Vector3(0,0.55,0))
	key.light_color = Color("ffe0b9")
	key.light_energy = 6.6
	key.spot_range = 8.1
	key.spot_angle = 47.0
	key.spot_angle_attenuation = 0.90
	key.spot_attenuation = 1.03
	key.light_specular = 0.76
	key.shadow_enabled = true
	key.shadow_bias = 0.035
	key.shadow_normal_bias = 0.42
	_light(Vector3(1.36,3.27,3.45),Color("ffecd7"),2.49,6.15)
	_light(Vector3(0.18,3.65,-2.55),Color("bddff9"),3.05,5.3)
	_light(Vector3(-4.68,2.11,-3.96),Color("ffcb89"),1.72,2.95)
	_light(Vector3(-5.06,3.34,-4.0),Color("a2d9ff"),1.54,3.75)
	_light(Vector3(4.94,3.23,-3.27),Color("a7d7ff"),2.3,4.32)


func frame(view: Vector2, focus: float, available: float) -> void:
	floor_material.set_shader_parameter("car_yaw",Vector2(cos(angle),sin(angle)))
	size = view
	centre_x = focus
	half_bay = available
	_compose()


func _compose() -> void:
	var factor := clampf(half_bay/433.0,0.56,1.09)
	var dist := 7.46/factor if not zoom else 5.68/factor
	var target := Vector3(0,0.79,0)
	camera.position = Vector3(0,1.97+lift,dist)
	camera.look_at(target)
	var half_fov := deg_to_rad(19.75 if not zoom else 19.0)
	camera.fov = rad_to_deg(atan(tan(half_fov)*size.y/720.0))*2.0
	var scale := camera.position.distance_to(target)*tan(deg_to_rad(camera.fov*0.5))*2.0
	camera.h_offset = (0.5*size.x-centre_x)*scale/size.y


func _light(p: Vector3, c: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = c
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 1.04
	light.light_specular = 0.52
	add_child(light)
