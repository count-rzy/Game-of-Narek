extends Node3D

const Road = preload("world/road.gd")
const Coupe = preload("art/coupe.gd")
const Motion = preload("driving/motion.gd")
const Dashboard = preload("ui/dashboard.gd")
var motion := Motion.new()
var car := Coupe.new()
var camera := Camera3D.new()
var hud := Dashboard.new()
var stopped := false
var finished := false
var camera_yaw := 0.0
var reported_moving := false
var reported_braking := false


func _ready() -> void:
	get_tree().auto_accept_quit = false
	add_child(Road.new())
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
	if finished:
		restart()
		return
	stopped = not stopped
	hud.clear_input()
	_update_scene(0.0,false)


func restart() -> void:
	motion = Motion.new()
	stopped = false
	finished = false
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
		if not reported_braking and motion.braking and motion.speed>0.1:
			reported_braking = true
			print("NAREK_BRAKING ",motion.speed)
	if motion.distance >= Road.LENGTH:
		finished = true
		stopped = true
		hud.clear_input()
	_update_scene(dt,false)


func _update_scene(dt: float, instant: bool) -> void:
	var pos := Vector3(motion.x,0.0,-motion.distance)
	car.position = pos
	car.rotation.y = motion.heading
	car.pose(motion.travelled if dt>0 else 0.0,motion.steer,motion.acceleration,motion.speed,motion.braking)
	var ratio := motion.speed/Motion.MAX_SPEED
	camera_yaw = 0.0 if instant else lerpf(camera_yaw,motion.heading*0.59,1-exp(-5*dt))
	var behind := Vector3(0,1.82+0.18*ratio,6.65+ratio*0.52).rotated(Vector3.UP,camera_yaw)
	camera.position = pos+behind
	camera.rotation = Vector3(-0.099,camera_yaw,0.0)
	# Keep the horizontal field of view usable on tall displays and tablets.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	camera.fov = 56.5+ratio*9.5+maxf(0,1.63-aspect)*18.0
	hud.present(motion,stopped,finished)
