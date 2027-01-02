extends Node3D
## The workshop has its own lighting and camera. The coupe itself is shared.
const Bay = preload("bay.gd")
var camera := Camera3D.new()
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
	camera.environment.ambient_light_color = Color("c4c9c8")
	camera.environment.ambient_light_energy = 0.47
	camera.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	Bay.new().build(self)
	_light(Vector3(-2.2,3.7,1.4),Color("fff0d8"),3.6,9.2,true)
	_light(Vector3(3.1,3.5,1.8),Color("deecf3"),2.4,9.4,false)
	_light(Vector3(0,3.9,-3.1),Color("e4eff4"),3.1,8.7,false)
	_light(Vector3(-4.3,2.2,-3.5),Color("ffd9a4"),1.1,3.8,false)
	_light(Vector3(4.6,2.7,-3.9),Color("e9e3d5"),0.75,3.8,false)


func frame(view: Vector2, focus: float, available: float) -> void:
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


func _light(p: Vector3, c: Color, energy: float, radius: float, shadows: bool) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = c
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 1.04
	light.light_specular = 0.72
	light.shadow_enabled = shadows
	light.shadow_bias = 0.035
	light.shadow_normal_bias = 0.45
	add_child(light)
