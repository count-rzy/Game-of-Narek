extends Node3D

const Road = preload("world/road.gd")
const Profile = preload("world/profile.gd")
const Coupe = preload("art/coupe.gd")
const Motion = preload("driving/motion.gd")
const Dashboard = preload("ui/dashboard.gd")
const Traffic = preload("driving/traffic.gd")
const Ledger = preload("economy/ledger.gd")
const Workshop = preload("garage/workshop.gd")
const Studio = preload("garage/studio.gd")
const DriveAudio = preload("audio/drive_audio.gd")
const CrashFx = preload("driving/crash_fx.gd")
const LensRain = preload("ui/lens_rain.gd")
const CRASH_DURATION := 1.85
var crash_fx := CrashFx.new()
var crash_active := false
var crash_time := 0.0
var crash_summary_fade := 1.0
var crash_origin := Vector3.ZERO
var crash_rotation := Vector3.ZERO
var crash_camera_origin := Vector3.ZERO
var crash_camera_rotation := Vector3.ZERO
var crash_camera_fov := 60.0
var crash_sign := 1.0
var crash_speed := 0.0
var crash_wall := false
var crash_yaw := 0.0
var crash_traffic_positions: Array[Vector3] = []
var sound := DriveAudio.new()
var shop := Workshop.new()
var studio := Studio.new()
var in_garage := false
var profile_path := "user://narek_"
var ledger := Ledger.new()
var traffic := Traffic.new()
var motion := Motion.new()
var road: Road
var car := Coupe.new()
var camera := Camera3D.new()
var hud := Dashboard.new()
var lens_rain := LensRain.new()
var rain_quality := 1
var stopped := false
var camera_yaw := 0.0
var camera_grade := 0.0
var camera_gap := 0.0
var camera_heave := 0.0
var reported_moving := false
var reported_steering := false
var reported_braking := false
var default_aa: Viewport.ScreenSpaceAA


func _ready() -> void:
	get_tree().auto_accept_quit = false
	default_aa = get_viewport().screen_space_aa
	ledger.open(profile_path)
	_load_rain_quality()
	shop.route = ledger.route
	road = Road.new(shop.route)
	add_child(road)
	add_child(traffic)
	add_child(car)
	camera.near = 0.16
	camera.far = 1050.0
	add_child(camera)
	add_child(studio)
	add_child(sound)
	add_child(crash_fx)
	# Camera drops stay beneath the touch HUD and never consume input.
	var lens_layer := CanvasLayer.new()
	lens_layer.layer=0
	add_child(lens_layer)
	lens_layer.add_child(lens_rain)
	var layer := CanvasLayer.new()
	layer.layer=2
	add_child(layer)
	layer.add_child(hud)
	layer.add_child(shop)
	shop.ledger = ledger
	shop.launch.connect(restart)
	shop.sound_requested.connect(sound.ui)
	shop.frame_changed.connect(studio.frame)
	shop.preview.connect(_preview)
	shop.rotated.connect(_rotate)
	shop.zoom_changed.connect(_zoom)
	hud.toggle_pause.connect(pause_drive)
	hud.garage.connect(enter_garage)
	hud.finish.connect(finish_drive)
	hud.fix_car.connect(repair)
	hud.cycle_rain_quality.connect(_cycle_rain_quality)
	hud.rain_quality=rain_quality
	hud.ledger = ledger
	enter_garage()
	print_debug("NAREK_READY")
	if OS.is_debug_build():
		print("NAREK_PROFILE ",ledger.balance," ",ledger.condition)
		if OS.get_name()=="Android":
			for frame in 5:
				await RenderingServer.frame_post_draw
			print("NAREK_RENDERED")


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		sound.set_backgrounded(true)
		if ledger.save_failed:
			ledger.save()
		if not stopped:
			pause_drive()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		sound.set_backgrounded(false)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if crash_active:
			return
		if in_garage:
			if shop.changed:
				shop._activate("cancel")
			else:
				sound.shutdown()
				get_tree().quit()
		elif not ledger.result.is_empty():
			enter_garage()
		else:
			pause_drive()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		sound.shutdown()
		if ledger.save_failed:
			ledger.save()
		get_tree().quit()


func _load_rain_quality() -> void:
	if profile_path.is_empty(): return
	var config:=ConfigFile.new()
	if config.load(profile_path+"settings.cfg")==OK:
		var setting=config.get_value("visual","rain_quality",1)
		if setting is int: rain_quality=clampi(setting,0,2)

func _cycle_rain_quality() -> void:
	rain_quality=(rain_quality+1)%3
	hud.rain_quality=rain_quality
	if OS.is_debug_build():
		print("NAREK_WEATHER_QUALITY ",rain_quality)
	hud.queue_redraw()
	sound.ui("click")
	if not in_garage:
		_apply_weather()
	if not profile_path.is_empty():
		var config:=ConfigFile.new()
		config.load(profile_path+"settings.cfg")
		config.set_value("visual","rain_quality",rain_quality)
		config.save(profile_path+"settings.cfg")

func _apply_weather() -> void:
	var state=motion.weather
	road.apply_weather(state.cloud,state.rain,state.road_wetness,rain_quality,
		state.snow,state.fog,state.scenery_wetness)
	car.set_weather(state.body_wetness,state.cloud)
	lens_rain.present(state.lens_wetness,state.clock,motion.speed,rain_quality)

func pause_drive() -> void:
	if in_garage or crash_active:
		return
	if not ledger.result.is_empty():
		restart()
		return
	stopped = not stopped
	sound.set_mode("pause" if stopped else "drive")
	sound.ui("click")
	hud.clear_input()
	_update_scene(0.0,false)


func finish_drive() -> void:
	if not ledger.result.is_empty():
		return
	ledger.bank(motion.distance)
	sound.set_mode("pause")
	sound.ui("confirm")
	if OS.is_debug_build():
		print("NAREK_SUMMARY ",ledger.balance," ",ledger.condition)
	stopped = true
	hud.clear_input()
	_update_scene(0.0,false)


func repair() -> void:
	if stopped and not in_garage and not crash_active and ledger.repair():
		sound.ui("confirm")
		if ledger.result=="Авария":
			car.damage(ledger.left,ledger.right)
			hud.queue_redraw()
		else:
			_update_scene(0.0,false)


func enter_garage() -> void:
	if crash_active:
		return
	_reset_crash()
	stopped = true
	in_garage = true
	_route_visuals(Profile.ALPINE)
	sound.set_mode("garage")
	hud.clear_input()
	hud.hide()
	road.hide()
	traffic.hide()
	studio.show()
	lens_rain.hide()
	car.set_weather(0.0,0.0)
	studio.camera.make_current()
	studio.angle = -0.94
	studio.lift = 0.0
	studio.zoom = false
	car.position = Vector3.ZERO
	car.rotation = Vector3(0,studio.angle,0)
	car.spin = 0
	car.pose(0,0,0,0,false)
	shop.open()
	if OS.is_debug_build():
		print("NAREK_GARAGE ",ledger.balance," ",ledger.installed.paint)


func _preview(fit: Dictionary, stage: int) -> void:
	car.equip(fit,stage,true)
	car.damage(ledger.left,ledger.right)


func _rotate(yaw: float, elevation: float) -> void:
	studio.angle = wrapf(studio.angle+yaw,-PI,PI)
	studio.lift = clampf(studio.lift+elevation,-1.13,1.26)
	car.rotation.y = studio.angle
	studio.frame(shop.size,shop.center,shop.center-shop.safe.position.x)


func _zoom(enabled: bool) -> void:
	studio.zoom = enabled
	studio.frame(shop.size,shop.center,shop.center-shop.safe.position.x)


func _route_visuals(route: int) -> void:
	if route==Profile.ALPINE:
		get_viewport().screen_space_aa = default_aa
	elif RenderingServer.get_current_rendering_method()!="gl_compatibility":
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if OS.has_feature("mobile") else Viewport.SCREEN_SPACE_AA_SMAA
	car.set_route(route)
	for other in traffic.vehicles:
		other.panes.set_shader_parameter("route",route)


func restart() -> void:
	if crash_active:
		return
	_reset_crash()
	in_garage = false
	shop.close()
	studio.hide()
	if road.route!=shop.route:
		road.free()
		road = Road.new(shop.route)
		add_child(road)
		ledger.route = shop.route
		ledger.save()
	road.show()
	traffic.show()
	hud.show()
	camera.make_current()
	ledger.begin()
	_route_visuals(road.route)
	car.equip(ledger.installed,ledger.restoration,false)
	traffic.reset(road.route)
	motion = Motion.new(road.route)
	road.weather_time=0.0
	motion.configure(ledger.installed,ledger.restoration)
	sound.new_drive(motion,ledger)
	stopped = false
	car.spin = 0.0
	hud.clear_input()
	_update_scene(0.0,true)
	if OS.is_debug_build():
		print("NAREK_DRIVING ",ledger.installed.paint)
		if OS.get_name()=="Android":
			_report_drive_frame(ledger.installed.paint)


func _report_drive_frame(paint: String) -> void:
	for frame in 5:
		await RenderingServer.frame_post_draw
	if not in_garage:
		print("NAREK_ROAD_VISIBLE ",paint)
		print("NAREK_ROUTE_VISIBLE ",road.route," ",paint)


func _physics_process(dt: float) -> void:
	if crash_active:
		_animate_crash(dt)
		return
	if stopped:
		if crash_summary_fade<1.0:
			crash_summary_fade = minf(1.0,crash_summary_fade+dt*3.8)
			hud.modulate.a = smoothstep(0.0,1.0,crash_summary_fade)
		return
	var controls := hud.controls()
	var old_distance := motion.distance
	motion.damage = (100-ledger.condition)*0.01
	motion.advance(dt,controls.x,controls.y>0,controls.z>0)
	var pre_impact_speed := motion.speed
	var wall_hit := motion.wall_speed>0.0
	ledger.advance(dt,motion.distance-old_distance,motion.speed)
	if motion.wall_speed>0:
		ledger.impact(motion.wall_side,motion.wall_speed,motion.wall_speed>=Traffic.HARD_SIDE)
	if ledger.result.is_empty():
		var contact_position:=Vector2(motion.x,motion.distance)
		var contact_speed:=motion.speed
		traffic.advance(dt,motion,ledger)
		if contact_position!=Vector2(motion.x,motion.distance) or contact_speed!=motion.speed:
			motion.reconcile_suspension()
	sound.update_drive(dt,motion,ledger)
	if not ledger.result.is_empty():
		# Accounting and simulation stop immediately, only the visual aftermath continues.
		_update_scene(dt,false)
		_begin_crash(pre_impact_speed,wall_hit)
		return
	if OS.is_debug_build():
		if not reported_moving and motion.speed>1.0:
			reported_moving = true
			print("NAREK_MOVING ",motion.speed)
		if not reported_steering and absf(motion.steer)>0.15 and absf(motion.lateral)>0.3:
			reported_steering = true
			print("NAREK_STEERING ",motion.steer," lateral ",motion.lateral)
		if not reported_braking and motion.braking and motion.speed>0.1:
			reported_braking = true
			print("NAREK_BRAKING ",motion.speed)
	_update_scene(dt,false)


func _update_scene(dt: float, instant: bool) -> void:
	var local_z := road.follow(motion.distance)
	traffic.sync(road.origin,motion.distance)
	if instant:
		motion.snap_suspension()
	var pos := Vector3(motion.x,motion.suspension.root_height,local_z)
	_apply_weather()
	road.weather_at(pos,motion.distance,dt)
	car.position = pos
	car.rotation = Vector3(atan(motion.grade),motion.heading,0.0)
	var ratio := motion.speed/motion.speed_limit
	car.pose(motion.travelled if dt>0 else 0.0,motion.wheel_angle(),motion.suspension.roll,
		motion.suspension.pitch,motion.braking,motion.suspension.offsets,motion.suspension.heave)
	car.damage(ledger.left,ledger.right)
	car.glass.set_shader_parameter("travel",fmod(motion.distance/23.0,1.0))
	car.rust.set_shader_parameter("travel",fmod(motion.distance/23.0,1.0))
	var look_ahead := motion.distance+10.0+motion.speed*0.42
	var line := motion.path.centre(look_ahead)-motion.path.centre(motion.distance)
	var road_yaw := -atan2(line,look_ahead-motion.distance)
	var yaw := motion.heading*0.57+road_yaw*0.32
	var grade := atan(motion.grade)
	camera_yaw = yaw if instant else lerpf(camera_yaw,yaw,1.0-exp(-5.7*dt))
	camera_grade = grade if instant else lerpf(camera_grade,grade,1.0-exp(-6.0*dt))
	camera_gap = 0.0 if instant else lerpf(camera_gap,motion.acceleration*0.019,1.0-exp(-4.8*dt))
	# Chase camera follows only a little sprung heave, not individual bumps.
	camera_heave=0.0 if instant else lerpf(camera_heave,motion.suspension.heave*0.22,1.0-exp(-5.0*dt))
	var behind := Vector3(0,1.82+0.18*ratio+camera_heave,6.65+ratio*0.52+camera_gap)
	behind = behind.rotated(Vector3.RIGHT,camera_grade).rotated(Vector3.UP,camera_yaw)
	camera.position = pos+behind
	camera.rotation = Vector3(-0.099+camera_grade+motion.pitch*0.035,camera_yaw,-motion.roll*0.14)
	if ledger.impact_time>0 and not stopped:
		var impulse := ledger.impact_time*ledger.impact_time
		camera.position.x += sin(ledger.impact_time*67)*impulse*0.22
		camera.rotation.z += ledger.impact_side*impulse*0.064
	_keep_camera_on_street()
	# Keep the horizontal field of view usable on tall displays and tablets.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	camera.fov = 56.5+ratio*9.5+maxf(0,1.63-aspect)*18.0
	hud.present(motion,stopped)


func _keep_camera_on_street() -> void:
	# At full steering lock the trailing camera can swing beyond the kerb
	# while the car is still on the street, straight into a column.
	if road.route!=Profile.JAPAN:
		return
	var centre := road.path.centre(road.origin*Profile.SPAN-camera.position.z)
	var limit := road.path.width-0.22
	camera.position.x = clampf(camera.position.x,centre-limit,centre+limit)


func _reset_crash() -> void:
	crash_active = false
	crash_time = 0.0
	crash_summary_fade = 1.0
	crash_fx.hide()
	hud.crash_progress = -1.0
	hud.modulate.a = 1.0


func _begin_crash(speed: float, wall: bool) -> void:
	stopped = true
	crash_active = true
	crash_time = 0.0
	crash_wall = wall
	crash_speed = clampf(speed/36.0,0.2,1.0)
	crash_sign = float(ledger.impact_side) if ledger.impact_side!=0 else 1.0
	crash_origin = car.position
	crash_rotation = car.rotation
	crash_camera_origin = camera.position
	crash_camera_rotation = camera.rotation
	crash_camera_fov = camera.fov
	crash_traffic_positions.clear()
	for other in traffic.vehicles:
		crash_traffic_positions.append(other.position)
	crash_yaw = -crash_sign*lerpf(0.20,0.52,crash_speed)
	motion.speed = 0.0
	motion.lateral = 0.0
	hud.clear_input()
	hud.crash_progress = 0.0
	hud.queue_redraw()
	sound.set_mode("crash")
	var contact := crash_origin+Vector3(crash_sign*0.9,0.5,0.0 if wall else -1.7)
	crash_fx.begin(contact,crash_sign,wall)
	if OS.is_debug_build():
		print("NAREK_CRASH_BEGIN ",ledger.lost)


func _animate_crash(dt: float) -> void:
	crash_time = minf(CRASH_DURATION,crash_time+dt)
	var t := crash_time
	var settle := 1.0-exp(-4.7*t)
	var impulse := exp(-5.5*t)
	var recoil := sin(t*21.0)*impulse
	var slide := lerpf(0.65,1.45,crash_speed)*settle
	# Deflect away from the impact, never drive forward into the stopped traffic car.
	var shift := -crash_sign*slide*(0.73 if crash_wall else 0.52)
	var centre := motion.path.centre(motion.distance)
	var limit := motion.path.edge-Motion.HALF_CAR-0.35
	var x := clampf(crash_origin.x+shift,centre-limit,centre+limit)
	var back := slide*(0.48 if crash_wall else 1.10)
	car.position = Vector3(x,crash_origin.y+maxf(0.0,0.10*recoil),crash_origin.z+back)
	car.rotation = crash_rotation+Vector3(0.025*recoil,crash_yaw*settle+crash_sign*0.07*recoil,0.0)
	car.pose(-dt*crash_speed*2.3*impulse,-crash_sign*0.19*settle,crash_sign*0.14*recoil,-0.18*impulse+0.055*sin(t*14.0)*impulse,true)
	# Keep the chase camera, easing to a slightly wider inspection of the wreck.
	var shift_camera := Vector3(shift*0.61,0.65*settle,back+0.85*settle)
	var shake := Vector3(sin(62*t),sin(83*t)*0.56,sin(51*t)*0.46)*0.15*crash_speed*impulse
	camera.position = crash_camera_origin+shift_camera+shake
	_keep_camera_on_street()
	camera.rotation = crash_camera_rotation+Vector3(-0.043*settle,crash_yaw*0.13*settle,crash_sign*0.055*recoil)
	camera.fov = crash_camera_fov+4.2*settle
	# Let the visible traffic coast away in the cinematic, with no simulation or payout.
	for i in crash_traffic_positions.size():
		var other = traffic.vehicles[i]
		if other.visible:
			other.position = crash_traffic_positions[i]+Vector3.FORWARD*(t*5.5+(1.6*settle if i==0 and not crash_wall else 0.0))
	crash_fx.sample(t,camera.position)
	sound.crash_tail(t)
	hud.crash_progress = t/CRASH_DURATION
	hud.queue_redraw()
	if t>=CRASH_DURATION:
		crash_active = false
		crash_fx.hide()
		sound.set_mode("pause")
		hud.crash_progress = -1.0
		hud.present(motion,true)
		crash_summary_fade = 0.0
		hud.modulate.a = 0.0
		if OS.is_debug_build():
			print("NAREK_CRASH_COMPLETE ",ledger.balance," ",ledger.condition)
