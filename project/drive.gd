extends Node3D

const Road = preload("world/road.gd")
const Coupe = preload("art/coupe.gd")
const Motion = preload("driving/motion.gd")
const Dashboard = preload("ui/dashboard.gd")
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
	add_child(road)
	add_child(car)
	camera.near = 0.16
	camera.far = 1050.0
	add_child(camera)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.toggle_pause.connect(pause_drive)
	hud.reset.connect(restart)
	_update_scene(0.0,true)
	print_debug("NAREK_READY")


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not stopped:
			pause_drive()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		pause_drive()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


func pause_drive() -> void:
	stopped = not stopped
	hud.clear_input()
	_update_scene(0.0,false)


func restart() -> void:
	motion = Motion.new()
	stopped = false
	car.spin = 0.0
	hud.clear_input()
	_update_scene(0.0,true)


func _physics_process(dt: float) -> void:
	if stopped:
		return
	var controls := hud.controls()
	motion.advance(dt,controls.x,controls.y>0,controls.z>0)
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
	var pos := Vector3(motion.x,motion.path.height_at(motion.distance),local_z)
	car.position = pos
	car.rotation = Vector3(atan(motion.grade),motion.heading,0.0)
	var ratio := motion.speed/Motion.MAX_SPEED
	var wheel_angle := motion.steer*lerpf(0.40,0.088,ratio)
	car.pose(motion.travelled if dt>0 else 0.0,wheel_angle,motion.roll,motion.pitch,motion.braking)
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
	# Keep the horizontal field of view usable on tall displays and tablets.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	camera.fov = 56.5+ratio*9.5+maxf(0,1.63-aspect)*18.0
	hud.present(motion,stopped)
