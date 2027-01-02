extends RefCounted
## Fixed-step arcade model. Positions in metres, velocity in m/s, yaw in radians.
const Profile = preload("../world/profile.gd")
const Catalog = preload("../garage/catalog.gd")
const Suspension = preload("suspension.gd")
const WeatherState = preload("weather_state.gd")
const MAX_SPEED := 52.0
const HALF_CAR := 1.03
const SHIFTS := [0.0, 11.8, 21.7, 32.2, 42.8, 54.0]
const PULL := [0.0, 7.25, 6.6, 5.65, 4.6, 3.65]
const GRIP := 14.5
const BRAKE_FORCE := 10.9
const MAX_WINTER_SLIP := 0.065 # Additional rear slip angle, radians (~3.7 degrees).

var path: Profile
var suspension: Suspension
var weather: WeatherState
var x := 2.4
var distance := 0.0
var speed := 0.0
var lateral := 0.0
var steer := 0.0
var heading := 0.0
var winter_slip := 0.0
var acceleration := 0.0
var side_acceleration := 0.0
var elapsed := 0.0
var travelled := 0.0
var braking := false
var at_edge := false
var shoulder := 0.0
var gear := 1
var revs := 0.0
var throttle := 0.0
var brake_pressure := 0.0
var shift_time := 0.0
var grade := 0.0
var roll := 0.0
var pitch := 0.0
var roll_velocity := 0.0
var pitch_velocity := 0.0
var damage := 0.0
var wall_speed := 0.0
var wall_side := 0
var rubbing := false
var torque := 1.0
var brake_gain := 1.0
var tire_gain := 1.0
var spring_travel := 1.0
var clutch_time := 0.16
var gearing := 1.0
var speed_limit := MAX_SPEED


func _init(route := Profile.ALPINE) -> void:
	path = Profile.new(route)
	suspension = Suspension.new(route)
	weather = WeatherState.new(route)
	if route==Profile.JAPAN:
		x = -path.lane


func configure(equipment: Dictionary, finish := 2) -> void:
	torque = Catalog.value(equipment,"engine")
	brake_gain = Catalog.value(equipment,"brakes")
	tire_gain = Catalog.value(equipment,"tires")
	spring_travel = Catalog.value(equipment,"suspension")
	clutch_time = Catalog.value(equipment,"clutch")
	gearing = Catalog.value(equipment,"gearbox")
	var health: float = [0.68,0.86,1.0][finish]
	torque *= health
	speed_limit = MAX_SPEED*gearing*health
	suspension.configure(spring_travel)
	snap_suspension()


func _powertrain(dt: float, gas: bool, brake: bool) -> void:
	braking = brake
	throttle = move_toward(throttle,1.0 if gas and not brake else 0.0,dt*(5.5 if gas else 8.0))
	brake_pressure = move_toward(brake_pressure,1.0 if brake else 0.0,dt*9.0)
	shift_time = maxf(0.0,shift_time-dt)
	if gear<5 and speed>=SHIFTS[gear]*gearing and shift_time==0.0:
		gear += 1
		shift_time = clutch_time
	elif gear>1 and speed<SHIFTS[gear-1]*gearing-2.8:
		gear -= 1
		shift_time = 0.0
	revs = clampf(speed/(SHIFTS[gear]*gearing),0.13,1.0)
	var drive: float = throttle*PULL[gear]*(0.88+0.12*sin(PI*revs))
	drive *= (1.0-0.30*damage)*torque/gearing
	if brake:
		drive = 0.0
	elif shift_time>0.0:
		drive *= 0.18
	var drag := 0.37+0.00105*speed*speed+0.7*(1.0-throttle)
	var stopping := brake_pressure*BRAKE_FORCE*brake_gain*(1.0-0.24*shoulder)*weather.brake_scale()
	if path.route==Profile.WINTER:
		stopping *= 0.76
	var gravel := shoulder*(0.8+0.21*speed)
	speed = clampf(speed+dt*(drive-drag-stopping-gravel-9.81*grade),0.0,speed_limit)


# Rear tyres on packed snow break away progressively under lateral load.
# Apply the extra yaw to the chassis only. Feeding it back into the requested
# direction of travel would amplify the slide while the driver unwinds.
func _snow_response(dt: float, requested_side: float, counter: bool) -> void:
	var demand := (requested_side-lateral)*signf(steer)
	var load := smoothstep(0.6,3.4,demand)*smoothstep(0.15,0.75,absf(steer))
	var looseness := (0.73+0.27*weather.snow)*smoothstep(8.0,24.0,speed)/tire_gain
	var goal := -signf(steer)*MAX_WINTER_SLIP*load*looseness
	var rate := 10.0 if absf(goal)>absf(winter_slip) else 5.5
	if counter or rubbing:
		goal = 0.0
		rate = 18.0
	winter_slip = lerpf(winter_slip,goal,1.0-exp(-dt*rate))


func advance(dt: float, turn: float, gas: bool, brake: bool) -> void:
	weather.advance(dt,distance,speed)
	var t := path.locate(distance)
	grade = Profile.slope(path.rise,t)
	var slope := Profile.slope(path.bend,t)
	var offset := x-Profile.sample(path.bend,t)
	shoulder = smoothstep(path.width-HALF_CAR-0.32,path.edge-HALF_CAR,absf(offset))
	var v0 := speed
	var side0 := lateral
	_powertrain(dt,gas,brake)
	var forward_speed := (speed+v0)*0.5
	var ratio := speed/speed_limit
	# The wheel winds up progressively. Small taps only trim the line at speed.
	var winding := 4.8-1.55*ratio if turn!=0 else 6.6
	var counter := turn*winter_slip>0.003
	if counter:
		winding = 7.2
	steer = move_toward(steer,clampf(turn,-1,1),dt*winding)
	var angle := lerpf(0.68,0.225,sqrt(ratio))*steer
	var assist := atan(slope)*(0.62 if path.route==Profile.JAPAN else 0.42)*(1.0-absf(steer)*0.45)
	var target := -(angle+assist)*minf(speed/2.2,1.0)
	heading = lerpf(heading-winter_slip,target,1.0-exp(-dt*(12.0-3.4*ratio)))
	# Reserve part of the tyre grip for braking. The chassis can point into a
	# corner before the velocity vector catches up, especially on gravel.
	var grip := GRIP*tire_gain*(1.0-0.45*shoulder)*(1.0-0.29*brake_pressure)*(1.0-0.21*damage)*weather.grip_scale()
	var requested_side := -sin(heading)*speed
	if path.route==Profile.WINTER:
		_snow_response(dt,requested_side,counter)
		heading += winter_slip
		grip *= 0.78-0.08*absf(winter_slip)/MAX_WINTER_SLIP
	lateral = move_toward(lateral,requested_side,grip*dt)
	lateral = clampf(lateral,-speed*0.69,speed*0.69)
	var sideways := (side0+lateral)*0.5
	var along := sqrt(maxf(0.0,forward_speed*forward_speed-sideways*sideways))
	travelled = forward_speed*dt
	distance += along*dt/sqrt(1.0+grade*grade)
	x += sideways*dt
	# Contain the car on the shoulder. Clear only the outward component so
	# counter-steering recovers control immediately without a sticky edge.
	t = path.locate(distance)
	var centre := Profile.sample(path.bend,t)
	var limit := path.edge-HALF_CAR
	wall_speed = 0.0
	if absf(x-centre)<limit-0.38:
		rubbing = false
	at_edge = absf(x-centre)>=limit
	if at_edge:
		var outward := signf(x-centre)
		x = centre+outward*limit
		var verge_velocity := Profile.slope(path.bend,t)*along
		var impact := maxf(0.0,(lateral-verge_velocity)*outward)
		if not rubbing and impact>0.45:
			wall_speed = impact
			wall_side = int(outward)
		rubbing = true
		lateral -= impact*outward
		speed = maxf(0.0,speed-impact*0.27)
		var remaining := exp(-18*dt)
		heading = lerpf(heading,-atan(Profile.slope(path.bend,t)),1.0-remaining)
		winter_slip *= remaining
	acceleration = lerpf(acceleration,clampf((speed-v0)/dt,-15,8),1.0-exp(-12*dt))
	side_acceleration = lerpf(side_acceleration,clampf((lateral-side0)/dt,-grip,grip),1.0-exp(-16*dt))
	_suspension(dt)
	if distance>0:
		elapsed += dt


func wheel_angle() -> float:
	return steer*lerpf(0.40,0.088,clampf(speed/speed_limit,0.0,1.0))

func snap_suspension() -> void:
	var t:=path.locate(distance)
	grade=Profile.slope(path.rise,t)
	suspension.snap(distance,x,heading,grade,wheel_angle())
	roll=0.0
	pitch=0.0
	roll_velocity=0.0
	pitch_velocity=0.0

func reconcile_suspension() -> void:
	var t:=path.locate(distance)
	grade=Profile.slope(path.rise,t)
	suspension.reconcile(distance,x,heading,grade,wheel_angle())
	roll=suspension.roll-suspension.support_roll
	pitch=suspension.pitch-suspension.support_pitch
	roll_velocity=suspension.roll_velocity
	pitch_velocity=suspension.pitch_velocity

func _suspension(dt: float) -> void:
	# Measure the new position, rather than yesterday's grade, after every
	# fixed simulation tick. Report the dynamic angles relative to the
	# support plane for the existing control/camera interface.
	var t:=path.locate(distance)
	grade=Profile.slope(path.rise,t)
	suspension.advance(dt,distance,x,heading,grade,wheel_angle(),acceleration,side_acceleration)
	roll=suspension.roll-suspension.support_roll
	pitch=suspension.pitch-suspension.support_pitch
	roll_velocity=suspension.roll_velocity
	pitch_velocity=suspension.pitch_velocity
