extends SceneTree
## Determinism, continuous state, actual braking/grip, material bindings,
## rain-quality controls, pause/garage resets and old profile isolation.
const Weather = preload("res://driving/weather_state.gd")
const Motion = preload("res://driving/motion.gd")
const Profile = preload("res://world/profile.gd")
const Surface = preload("res://world/road_surface.gd")
const Store = preload("res://economy/profile_store.gd")
var failed:=false
var game

func _initialize() -> void: run.call_deferred()
func check(ok: bool,label: String) -> void:
	if not ok:
		printerr("FAIL WEATHER ",label)
		failed=true

func values(w: Weather) -> Array[float]:
	return [w.cloud,w.rain,w.road_wetness,w.body_wetness,w.lens_wetness,w.snow,w.fog,w.scenery_wetness]

func forecast_cycle() -> void:
	for route in [Profile.ALPINE,Profile.WINTER,Profile.JAPAN]:
		var a:=Weather.new(route)
		var b:=Weather.new(route)
		var peak:=0.0
		var peak_snow:=0.0
		var peak_fog:=0.0
		var peak_scenery:=0.0
		var peak_wet:=0.0
		var peak_body:=0.0
		var maximum_change:=0.0
		var lag_seen:=false
		var previous:=values(a)
		var bounded:=true
		var deterministic:=true
		var period: float=[1900.0,2100.0,1650.0][route]
		for tick in int(period/27.0*60.0):
			var d:=float(tick)*27.0/60.0
			a.advance(1.0/60.0,d,27.0)
			b.advance(1.0/60.0,d,27.0)
			var state:=values(a)
			deterministic=deterministic and state==values(b)
			for i in state.size():
				bounded=bounded and state[i]>=0.0 and state[i]<=1.0
				maximum_change=maxf(maximum_change,absf(state[i]-previous[i]))
			previous=state
			peak=maxf(peak,a.rain)
			peak_fog=maxf(peak_fog,a.fog)
			peak_snow=maxf(peak_snow,a.snow)
			peak_scenery=maxf(peak_scenery,a.scenery_wetness)
			peak_wet=maxf(peak_wet,a.road_wetness)
			peak_body=maxf(peak_body,a.body_wetness)
			if a.rain<0.1 and a.road_wetness>0.35 and d>period*0.65: lag_seen=true
			bounded=bounded and a.grip_scale()>=1.0-Weather.MAX_WET_GRIP_LOSS and a.grip_scale()<=1.0
			bounded=bounded and a.brake_scale()>=1.0-Weather.MAX_WET_BRAKE_LOSS and a.brake_scale()<=1.0
		check(deterministic,"identical deterministic schedule")
		check(peak_fog>0.8 and a.fog<0.1,"mist builds then clears on every route")
		check(bounded and maximum_change<0.025,"all variables stay bounded and change smoothly at 60Hz")
		if route!=Profile.WINTER:
			check(peak>0.6 and peak_wet>0.45 and peak_body>peak_wet*0.90,"nontrivial precipitation and accumulated wet surfaces")
			check(peak_scenery>0.42 and a.scenery_wetness>a.road_wetness and peak_snow==0.0,"scenery damp after shower")
			check(lag_seen,"wet road persists after rain decreases")
		else:
			check(peak_snow>0.85 and a.snow<0.43 and peak_scenery==0.0,"dynamic dry flurries")
			check(peak==0.0 and a.lens_wetness==0.0 and peak_wet<0.14,"winter retains snow without liquid rain")
		var scenery_before:=a.scenery_wetness
		var wet_before:=a.road_wetness
		var body_before:=a.body_wetness
		for i in 60*60: a.advance(1.0/60.0,period*0.94,0.0)
		check(a.road_wetness<wet_before and a.body_wetness<body_before,"gradual evaporation in dry weather")
		if route!=Profile.WINTER:
			check(a.scenery_wetness<scenery_before*0.2,"scenery dries after sky clears")
		check(a.rain<0.002 and a.lens_wetness<0.002,"camera droplets clear after rain")
		check(Weather.forecast(route,0.0).distance_to(Weather.forecast(route,period-0.01))<0.001,"seam continuous")
		print("WEATHER ROUTE ",route," rain peak=",peak," wet=",peak_wet," body=",peak_body," max tick=",maximum_change," dry remnant=",a.road_wetness)

func braking_and_grip() -> void:
	# Isolate the modest wet-road friction term at the same initial speed,
	# hardware, route and distance; the wet state then evaporates normally.
	var dry:=Motion.new()
	var wet:=Motion.new()
	dry.speed=100.0/3.6
	wet.speed=dry.speed
	wet.weather.road_wetness=1.0
	var ticks:=0
	while (dry.speed>0.0 or wet.speed>0.0) and ticks<500:
		dry.advance(1.0/60.0,0.0,false,true)
		wet.advance(1.0/60.0,0.0,false,true)
		ticks+=1
	check(dry.speed==0 and wet.speed==0 and wet.distance>dry.distance*1.015 and wet.distance<dry.distance*1.15,"wet braking distance longer, bounded")
	print("WEATHER BRAKE dry=",dry.distance," wet=",wet.distance)
	dry=Motion.new();wet=Motion.new()
	dry.speed=25.0;wet.speed=25.0
	wet.weather.road_wetness=1.0
	for i in 9:
		dry.advance(1.0/60.0,-1.0,false,false)
		wet.advance(1.0/60.0,-1.0,false,false)
	check(absf(wet.lateral)<absf(dry.lateral) and absf(wet.lateral)>absf(dry.lateral)*0.84,"wet lateral grip lower but arcade controllable")

func touch_quality() -> void:
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=7;e.pressed=down;e.position=game.hud.buttons.rain_quality.get_center()
		root.push_input(e,true)

func render_bindings() -> void:
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	game.set_physics_process(false)
	for i in 4: await process_frame
	game.restart()
	var w: Weather=game.motion.weather
	check(w.road_wetness==0.0 and not game.lens_rain.visible,"dry first entry")
	# QA places the player on the rainy part of the same deterministic route.
	# Actual Drive ticks then accumulate water at rest; no artificial payout.
	game.motion.distance=630.0
	game.motion.x=Surface.centre_at(Profile.ALPINE,630.0)
	game.motion.speed=0.0
	game._update_scene(0.0,true)
	var cash: int=game.ledger.balance
	for i in 720: game._physics_process(1.0/60.0)
	check(w.rain>0.6 and w.road_wetness>0.48 and w.body_wetness>0.55,"actual rain wets road and body gradually")
	check(game.motion.speed==0.0 and game.ledger.balance==cash and game.ledger.earned==0,"waiting in rain earns nothing")
	check(game.lens_rain.visible and game.lens_rain.amount>0.4,"bounded camera droplets live")
	var road_material = game.road.slots[0].ground
	check(w.scenery_wetness>0.4 and absf(game.road.scenery_applied-w.scenery_wetness)<0.021,"scenery follows simulation")
	check(absf(float(road_material.get_shader_parameter("weather_wetness"))-w.road_wetness)<0.016,"material wetness follows actual simulation")
	for material in [game.car.rust,game.car.glass]:
		check(is_equal_approx(float(material.get_shader_parameter("wetness")),w.body_wetness),"vehicle shader receives body moisture")
	var prev:=values(w)
	game.pause_drive()
	check(game.stopped,"pause")
	touch_quality()
	check(game.lens_rain.material==game.lens_rain.refraction,"full quality refracts")
	check(game.rain_quality==2 and game.lens_rain.quality==2,"full quality through real touch control")
	touch_quality()
	check(game.rain_quality==0 and not game.lens_rain.visible and not game.road.rain_field.visible,"off disables particles/drops only")
	for i in 60: game._physics_process(1.0/60.0)
	check(values(w)==prev and game.ledger.balance==cash,"quality/pause cannot alter simulated weather or wallet")
	check(float(road_material.get_shader_parameter("weather_wetness"))>0.4,"quality off keeps wet material")
	touch_quality()
	check(game.lens_rain.material==null,"low quality skips screen copy")
	check(game.rain_quality==1 and game.lens_rain.visible,"low quality restores droplets")
	# Persist the preference separately from the old two-slot wallet format.
	var prefix:=ProjectSettings.globalize_path("res://../build/weather-profile-%d-" % OS.get_process_id())
	var file:=ConfigFile.new()
	file.set_value("wallet","revision",1)
	file.set_value("wallet","coins",73)
	file.set_value("car","left",5)
	file.set_value("car","right",7)
	check(file.save(prefix+"1.cfg")==OK,"legacy fixture")
	game.profile_path=prefix
	touch_quality()
	check(game.rain_quality==2,"save quality")
	game.rain_quality=1
	game._load_rain_quality()
	check(game.rain_quality==2,"persisted display quality")
	var saved:=Store.new(prefix).load_state()
	check(saved.get("balance")==73 and saved.get("left")==5 and saved.get("right")==7,"weather setting leaves legacy wallet untouched")
	DirAccess.remove_absolute(prefix+"settings.cfg")
	DirAccess.remove_absolute(prefix+"1.cfg")
	game.profile_path=""
	game.finish_drive()
	game.enter_garage()
	check(not game.lens_rain.visible and float(game.car.rust.get_shader_parameter("wetness"))==0.0,"garage clears rain and water")
	game.restart()
	check(game.motion.weather.road_wetness==0.0 and float(game.road.slots[0].ground.get_shader_parameter("weather_wetness"))==0.0,"restart same pooled road dries fresh run")
	game.shop.route=Profile.WINTER
	game.restart()
	game.motion.distance=630.0
	game.motion.x=Surface.centre_at(Profile.WINTER,630.0)
	game._update_scene(0.0,true)
	for i in 420: game._physics_process(1.0/60.0)
	check(game.motion.weather.rain==0 and not game.lens_rain.visible and game.road.weather!=null and game.road.rain_field==null,"real winter snowfall retained")
	check(game.motion.weather.snow>0.75 and game.road.weather.multimesh.visible_instance_count>1600,"strong snowfall")
	game.pause_drive()
	var snow_before:=values(game.motion.weather)
	touch_quality()
	check(game.rain_quality==0 and not game.road.weather.visible and snow_before==values(game.motion.weather),"off disables flakes only")
	touch_quality()
	check(game.road.weather.visible and game.road.weather.multimesh.visible_instance_count<=1400,"snow returns within budget")
	print("WEATHER BINDINGS OK")
	game.sound.shutdown();game.queue_free()
	await process_frame;await create_timer(0.35).timeout

func run() -> void:
	forecast_cycle()
	braking_and_grip()
	await render_bindings()
	if not failed: print("WEATHER_TEST_OK")
	quit(1 if failed else 0)
