extends SceneTree
const Road = preload("res://world/road.gd")
const Profile = preload("res://world/profile.gd")
var bad:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,msg:String)->void:
	if not ok:
		bad+=1
		printerr("FAIL ",msg)
func run()->void:
	for track in 3:
		var road=Road.new(track)
		root.add_child(road)
		var baseline_sun:float=road.weather_sun.light_energy
		var baseline_fog:float=road.weather_environment.fog_density
		check(road.slots.size()==10,"ten sector slots")
		road.apply_weather(0.8,0.72,0.65,2)
		check(road.weather_sun.light_energy<baseline_sun and road.weather_environment.fog_density>baseline_fog,"overcast light and mist")
		for slot in road.slots:
			check(is_equal_approx(float(slot.ground.get_shader_parameter("weather_wetness")),0.65),"wet uniform all sectors")
			check(is_equal_approx(float(slot.ground.get_shader_parameter("weather_cloud")),0.8),"cloud uniform all sectors")
		road.follow(518.0)
		for slot in road.slots:
			check(is_equal_approx(float(slot.ground.get_shader_parameter("weather_wetness")),0.65),"wet persists recycling")
		if track==Profile.WINTER:
			check(road.rain_field==null and road.weather!=null,"winter snow only")
		else:
			check(road.rain_field.visible and road.rain_field.multimesh.visible_instance_count==468,"full particles")
		road.apply_weather(0.8,0.72,0.65,1)
		if track!=Profile.WINTER:
			check(road.rain_field.multimesh.visible_instance_count==158,"low particles")
		road.apply_weather(0.8,0.72,0.65,0)
		if track!=Profile.WINTER:
			check(not road.rain_field.visible and road.rain_field.multimesh.visible_instance_count==0,"quality off only rain graphics")
		for slot in road.slots:
			check(is_equal_approx(float(slot.ground.get_shader_parameter("weather_wetness")),0.65),"quality independent wetness")
		check(road.weather_sun.light_energy<baseline_sun,"quality independent storm lighting")
		var overcast_fog: float=road.weather_environment.fog_density
		road.apply_weather(0.8,0.72,0.65,2,0.9,0.95,0.52)
		check(road.weather_environment.fog_density>overcast_fog and road.weather_environment.fog_density<0.012,"fog bank distinct from cloud cover")
		if track==Profile.WINTER:
			check(road.weather.multimesh.visible_instance_count==2070,"snow budget")
		road.follow(3300.0)
		for slot in road.slots:
			var damp: float=0.0 if track==Profile.WINTER else 0.52
			for surface in [slot.forest_floor,slot.vegetation,slot.paint,slot.petals]:
				if surface:
					check(is_equal_approx(float(surface.get_shader_parameter("dampness")),damp),"recycled scenery dampness")
		road.apply_weather(0,0,0,2)
		check(road.scenery_applied==0.0 and is_equal_approx(road.weather_environment.fog_sky_affect,0.02),"fog and scenery reset")
		check(is_equal_approx(road.weather_sun.light_energy,baseline_sun) and is_equal_approx(road.weather_environment.fog_density,baseline_fog),"restore exact dry baseline")
		road.free()
	print("WEATHER_VISUAL_TEST_OK" if bad==0 else "WEATHER_VISUAL_FAILED")
	quit(0 if bad==0 else 1)
