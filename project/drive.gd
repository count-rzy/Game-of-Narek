extends Node3D

const Road = preload("world/road.gd")
const Coupe = preload("art/coupe.gd")
const Motion = preload("driving/motion.gd")
const Dashboard = preload("ui/dashboard.gd")
const Traffic = preload("driving/traffic.gd")
const Ledger = preload("economy/ledger.gd")
const Workshop = preload("garage/workshop.gd")
const Studio = preload("garage/studio.gd")
const DriveAudio = preload("audio/drive_audio.gd")
var sound := DriveAudio.new()
var shop := Workshop.new()
var studio := Studio.new()
var in_garage := false
var profile_path := "user://narek_"
var ledger := Ledger.new()
var traffic := Traffic.new()
var motion := Motion.new()
var road := Road.new()
var car := Coupe.new()
var camera := Camera3D.new()
var hud := Dashboard.new()
var stopped := false
var camera_yaw := 0.0
var camera_grade := 0.0
var camera_gap := 0.0
var reported_moving := false
var reported_steering := false
var reported_braking := false


func _ready() -> void:
	get_tree().auto_accept_quit = false
	ledger.open(profile_path)
	add_child(road)
	add_child(traffic)
	add_child(car)
	camera.near = 0.16
	camera.far = 1050.0
	add_child(camera)
	add_child(studio)
	add_child(sound)
	var layer := CanvasLayer.new()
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
		if in_garage:
			if shop.changed:
				shop._activate("cancel")
			else:
				sound.set_backgrounded(true)
				get_tree().quit()
		elif not ledger.result.is_empty():
			enter_garage()
		else:
			pause_drive()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		sound.set_backgrounded(true)
		if ledger.save_failed:
			ledger.save()
		get_tree().quit()


func pause_drive() -> void:
	if in_garage:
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
	if stopped and not in_garage and ledger.repair():
		sound.ui("confirm")
		_update_scene(0.0,false)


func enter_garage() -> void:
	stopped = true
	in_garage = true
	sound.set_mode("garage")
	hud.clear_input()
	hud.hide()
	road.hide()
	traffic.hide()
	studio.show()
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


func restart() -> void:
	in_garage = false
	shop.close()
	studio.hide()
	road.show()
	traffic.show()
	hud.show()
	camera.make_current()
	ledger.begin()
	car.equip(ledger.installed,ledger.restoration,false)
	traffic.reset()
	motion = Motion.new()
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


func _physics_process(dt: float) -> void:
	if stopped:
		return
	var controls := hud.controls()
	var old_distance := motion.distance
	motion.damage = (100-ledger.condition)*0.01
	motion.advance(dt,controls.x,controls.y>0,controls.z>0)
	ledger.advance(dt,motion.distance-old_distance,motion.speed)
	if motion.wall_speed>0:
		ledger.impact(motion.wall_side,motion.wall_speed,motion.wall_speed>=Traffic.HARD_SIDE)
	if ledger.result.is_empty():
		traffic.advance(dt,motion,ledger)
	sound.update_drive(dt,motion,ledger)
	if not ledger.result.is_empty():
		sound.set_mode("pause")
		stopped = true
		motion.speed = 0.0
		motion.lateral = 0.0
		hud.clear_input()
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
	var pos := Vector3(motion.x,motion.path.height_at(motion.distance),local_z)
	car.position = pos
	car.rotation = Vector3(atan(motion.grade),motion.heading,0.0)
	var ratio := motion.speed/motion.speed_limit
	var wheel_angle := motion.steer*lerpf(0.40,0.088,ratio)
	car.pose(motion.travelled if dt>0 else 0.0,wheel_angle,motion.roll,motion.pitch,motion.braking)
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
	var behind := Vector3(0,1.82+0.18*ratio,6.65+ratio*0.52+camera_gap)
	behind = behind.rotated(Vector3.RIGHT,camera_grade).rotated(Vector3.UP,camera_yaw)
	camera.position = pos+behind
	camera.rotation = Vector3(-0.099+camera_grade,camera_yaw,-motion.roll*0.12)
	if ledger.impact_time>0 and not stopped:
		var impulse := ledger.impact_time*ledger.impact_time
		camera.position.x += sin(ledger.impact_time*67)*impulse*0.22
		camera.rotation.z += ledger.impact_side*impulse*0.064
	# Keep the horizontal field of view usable on tall displays and tablets.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	camera.fov = 56.5+ratio*9.5+maxf(0,1.63-aspect)*18.0
	hud.present(motion,stopped)
