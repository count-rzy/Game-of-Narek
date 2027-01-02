extends SceneTree
## Water must not replace any of the approved KX-81 parts or their permanent finish.
const Coupe = preload("res://art/coupe.gd")
const Catalog = preload("res://garage/catalog.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL VEHICLE WEATHER ",label)
		failed=true

func verify_water(car: Coupe, water: float, cloud: float) -> void:
	for material in [car.rust,car.glass]:
		check(material.get_shader_parameter("weather_cloud")==cloud,"reflected sky")
	for material in [car.rust,car.glass,car.chrome,car.aero_finish,
			car.materials["Lamp_Clear_Cover"].material_override,car.materials["Carbon_Aero"].material_override]:
		check(material.get_shader_parameter("wetness")==water,"wet exterior")
		check(material.get_shader_parameter("wear")==car.wear,"damage preserved on exterior")
	check(car.brake.get_shader_parameter("braking")==1.0,"working stop light")
	check(car.materials["Interior_Seat"].material_override==null,"dry interior")

func run() -> void:
	var car := Coupe.new()
	root.add_child(car)
	await process_frame
	# Godot can cache an unknown parameter on a material even if the shader no
	# longer declares it. Inspect the actual shader interface as well.
	for material: ShaderMaterial in [car.rust,car.glass,car.chrome,car.materials["Lamp_Clear_Cover"].material_override]:
		var names := []
		for uniform in material.shader.get_shader_uniform_list():
			names.append(uniform.name)
		check("wetness" in names,"declared wetness on "+material.shader.resource_path)
		if material in [car.rust,car.glass]:
			check("weather_cloud" in names,"declared cloud cover on "+material.shader.resource_path)
	car.damage(14,23)
	car.pose(0.15,0.21,0.01,0.02,true)
	var count := 0
	for rim: String in ["steel","bronze","silver"]:
		for aero: String in ["stock","street","track"]:
			for light: String in ["classic","amber","led"]:
				for stage in 3:
					var fit := {"rims":rim,"aero":aero,"lights":light,"paint":"blue"}
					car.equip(fit,stage,false)
					var kit := car.aero.mesh
					var alloy := car.wheel_alloys[0].mesh
					var paint := car.materials["Body_Paint_Midnight_Titanium"] as MeshInstance3D
					for state: Vector2 in [Vector2.ZERO,Vector2(0.0,0.75),Vector2(1.1,1.2),Vector2(0.25,0.0),Vector2(-0.1,-0.2)]:
						car.set_weather(state.x,state.y)
						verify_water(car,clampf(state.x,0.0,1.0),clampf(state.y,0.0,1.0))
						check(paint.material_override==car.rust and car.rust.get_shader_parameter("finish_level")==float(stage),"restoration stage")
						check(car.rust.get_shader_parameter("enamel")==Catalog.value(fit,"paint"),"enamel")
						check(car.brake.get_shader_parameter("lens_type")==Catalog.value(fit,"lights"),"lamp option")
						check(car.aero.mesh==kit and car.wheel_alloys[0].mesh==alloy,"installed meshes")
					count+=1
	car.set_weather(1.0,1.0)
	car.equip({},2,true)
	verify_water(car,0.0,0.0)
	check(count==81,"all equipment and restoration combinations")
	car.queue_free()
	await process_frame
	if not failed: print("VEHICLE_WEATHER_TEST_OK combinations=",count)
	quit(1 if failed else 0)
