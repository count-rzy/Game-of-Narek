extends Node
## Test-only driver for the isolated Android QA APK and desktop capture.
## No scenes, camera angles, materials or weather uniforms are substituted.
const Profile = preload("res://world/profile.gd")
const DT := 1.0/60.0
const OUTPUT := "res://../build/weather/"
var game
var android := OS.get_name()=="Android"
var rendering := DisplayServer.get_name()!="headless"
var failed := false
var directory := ""

func _ready() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failed=true
		printerr("NAREK_QA_WEATHER_FAIL ",reason)

func start(route: int, distance: float, soaked := true) -> void:
	game.shop.route=route
	game.restart()
	var car=game.motion
	car.distance=distance
	car.x=car.path.centre(distance)
	car.speed=25.0
	car.gear=3
	var t: float=car.path.locate(distance)
	car.heading=-atan(Profile.slope(car.path.bend,t))
	car.lateral=-sin(car.heading)*car.speed
	if soaked:
		# Pre-roll the deterministic forecast, independent of GPU speed.
		for i in 960:
			car.weather.advance(DT,distance,car.speed)
		game.road.weather_time=car.weather.clock
	game._update_scene(0.0,true)

func touch(button: String, down: bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=4
	e.pressed=down
	e.position=game.hud.buttons[button].get_center()
	get_viewport().push_input(e,true)

func step(frame: int, winter: bool) -> void:
	if winter:
		if frame==0: touch("right",true)
		if frame==20:
			touch("right",false)
			touch("left",true)
		if frame==32: touch("left",false)
	game._physics_process(DT)
	game.hud._animate_instruments(DT)

func check_image(image: Image, label: String) -> void:
	# A failed vegetation pipeline can replace entire treelines with
	# solid black under software Vulkan without a shader compile error.
	var black := 0
	var samples := 0
	for y in range(0,image.get_height(),12):
		for x in range(0,image.get_width(),12):
			var pixel := image.get_pixel(x,y)
			if pixel.r==0.0 and pixel.g==0.0 and pixel.b==0.0: black+=1
			samples+=1
	check(black*100<samples,"black pixels in "+label)


func still(label: String) -> void:
	if rendering:
		for i in 3: await RenderingServer.frame_post_draw
		if not android:
			var image := get_viewport().get_texture().get_image()
			check_image(image,label)
			check(image.save_png(directory+label+".png")==OK,"PNG "+label)
	print("NAREK_QA_WEATHER_",label.to_upper()," d=",game.motion.distance,
		" rain=",game.motion.weather.rain," snow=",game.motion.weather.snow,
		" fog=",game.motion.weather.fog," slip_deg=",rad_to_deg(game.motion.winter_slip))
	if android:
		await get_tree().create_timer(7.0).timeout

func clip(winter: bool) -> void:
	var label := "winter" if winter else "rain"
	if android:
		print("NAREK_QA_WEATHER_",label.to_upper(),"_VIDEO")
		await get_tree().create_timer(2.0).timeout
	var started:=Time.get_ticks_msec()
	var ticks:=0
	var peak:=0.0
	while ticks<120:
		# Slow motion on the emulator so ADB can catch the steering transient.
		# Desktop capture is two fixed simulation steps per 30 fps frame.
		var end:=mini(120,1+int((Time.get_ticks_msec()-started)*0.015)) if android else ticks+2
		while ticks<end:
			step(ticks,winter)
			peak=maxf(peak,absf(game.motion.winter_slip))
			ticks+=1
		if rendering:
			await RenderingServer.frame_post_draw
			if not android:
				var image := get_viewport().get_texture().get_image()
				if ticks%10==0: check_image(image,label+" clip")
				check(image.save_jpg(directory+"frames/%s-%03d.jpg"%[label,int(ticks/2)],0.96)==OK,"video frame")
	check(not game.crash_active and game.ledger.hits==0 and not game.motion.at_edge,"uninterrupted drive "+label)
	if winter:
		check(peak>0.025 and absf(game.motion.winter_slip)<0.001,"winter slide and recovery")
	print("NAREK_QA_CLIP ",label," max_slip_deg=",rad_to_deg(peak)," offset=",game.motion.x-game.motion.path.centre(game.motion.distance))

func run() -> void:
	if rendering and not android:
		directory=ProjectSettings.globalize_path(OUTPUT)
		check(DirAccess.make_dir_recursive_absolute(directory+"frames")==OK,"capture directory")
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	add_child(game)
	game.set_physics_process(false)
	game.hud.set_process(false)
	game.ledger.restoration=2
	game.rain_quality=2
	game.hud.rain_quality=2
	for i in 5: await get_tree().process_frame
	start(Profile.ALPINE,48.0,false)
	for i in 12: step(i,false)
	check(game.motion.weather.rain==0.0 and not game.lens_rain.visible,"clear start")
	await still("dry")
	start(Profile.ALPINE,630.0)
	for i in 12: step(i,false)
	check(game.motion.weather.rain>0.6 and game.lens_rain.visible,"actual rain and drops")
	await still("rain")
	await clip(false)
	start(Profile.WINTER,630.0)
	for i in 20: step(i,true)
	check(game.motion.weather.snow>0.75 and game.motion.weather.rain==0.0 and not game.lens_rain.visible,"snow only")
	check(absf(game.motion.winter_slip)>0.025,"winter steering")
	await still("winter")
	start(Profile.WINTER,630.0)
	await clip(true)
	if not android:
		start(Profile.ALPINE,1310.0)
		for i in 12: step(i,false)
		check(game.motion.weather.fog>0.8,"mist bank")
		await still("fog")
		start(Profile.JAPAN,590.0)
		for i in 12: step(i,false)
		await still("japan")
	game.sound.shutdown()
	game.queue_free()
	await get_tree().process_frame
	# A fixed frame rate can advance simulation timers faster than the
	# audio mixer releases its playback handles. Allow real time to drain.
	var until := Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<until:
		if not android: OS.delay_msec(20)
		await get_tree().process_frame
	if not failed: print("NAREK_QA_WEATHER_OK")
	if not android: get_tree().quit(1 if failed else 0)
