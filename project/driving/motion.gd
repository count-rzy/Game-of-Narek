extends RefCounted
## State in metres and seconds. Steering sets a target heading, not a lane.
const Road = preload("../world/road.gd")
const MAX_SPEED := 48.0
var x := 2.4
var distance := 0.0
var speed := 0.0
var steer := 0.0
var heading := 0.0
var acceleration := 0.0
var elapsed := 0.0
var travelled := 0.0
var braking := false
var at_edge := false


func advance(dt: float, turn: float, gas: bool, brake: bool) -> void:
	if distance >= Road.LENGTH:
		return
	steer = move_toward(steer,turn,dt*(7.5 if turn==0.0 else 3.65))
	braking = brake
	var previous := speed
	var ratio := speed/MAX_SPEED
	if braking:
		speed = move_toward(speed,0.0,dt*13.8)
	elif gas:
		speed = minf(speed+dt*(7.1-5.4*ratio*ratio),MAX_SPEED)
	else:
		speed = move_toward(speed,0.0,dt*(1.9+2.6*ratio))
	var target := -steer*lerpf(0.70,0.255,ratio)*minf(1.0,speed/3.0)
	heading = lerpf(heading,target,1.0-exp(-11.0*dt))
	travelled = speed*dt
	distance = minf(Road.LENGTH,distance+cos(heading)*travelled)
	x -= sin(heading)*travelled
	var offset := x-Road.centre(distance)
	at_edge = absf(offset) >= Road.EDGE-1.03
	if at_edge:
		x = Road.centre(distance)+signf(offset)*(Road.EDGE-1.03)
		speed = move_toward(speed,0.0,dt*minf(speed*0.8,16))
		heading *= exp(-dt*12.0)
	acceleration = lerpf(acceleration,clampf((speed-previous)/dt,-15,8),1.0-exp(-9*dt))
	if distance>0.0:
		elapsed += dt
