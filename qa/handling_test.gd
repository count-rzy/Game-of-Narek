extends SceneTree
## Fixed-step handling through Motion, without rendering or a saved profile.
const Motion = preload("res://driving/motion.gd")
const Profile = preload("res://world/profile.gd")
const DT := 1.0/60.0
const TURN_TICKS := 17
var failed := false


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL HANDLING ",label)


func dry_reference(route: int, first: Vector4, last: Vector4) -> void:
	# Measurements from the unmodified 0.8.1 controller, 60 Hz, stock car.
	# Compare position, lateral velocity and yaw at turn-in and after braking.
	var m := Motion.new(route)
	m.speed = 25.0
	m.x = 0.0
	for tick in 90:
		var turn := 1.0 if tick<15 else -1.0 if tick<27 else 0.0
		m.advance(DT,turn,tick<15,tick>=27)
		check(m.winter_slip==0.0 and m.weather.road_wetness==0.0,"dry launch")
		if tick==14 or tick==89:
			var state := Vector4(m.x,m.distance,m.lateral,m.heading)
			check(state.distance_to(first if tick==14 else last)<0.0001,"0.8.1 dry path and yaw on route %d" % route)
	var speed := 12.167812 if route==Profile.ALPINE else 11.429346
	check(absf(m.speed-speed)<0.0001,"0.8.1 dry braking on route %d" % route)


func stop_distance(route: int, wet: bool) -> float:
	var m := Motion.new(route)
	m.speed = 100.0/3.6
	if wet:
		m.weather.road_wetness = 1.0
	for tick in 360:
		m.advance(DT,0.0,false,true)
		check(m.winter_slip==0.0,"straight braking induces no yaw")
		if m.speed==0.0:
			return m.distance
	check(false,"braking timeout")
	return INF


func snow_turn(side: float, counter: bool, tire := "factory", heavy := false, speed := 25.0) -> Dictionary:
	var m := Motion.new(Profile.WINTER)
	m.x = 0.0
	m.speed = speed
	m.configure({"tires":tire})
	if heavy:
		# Same geometry and inputs. Only the initial snowfall changes.
		m.weather.snow = 1.0
	var peak := 0.0
	var peak_angle := 0.0
	var recovery := 0
	var entry_velocity := 0.0
	var max_offset := 0.0
	for tick in TURN_TICKS+60:
		var turn := side if tick<TURN_TICKS else -side if counter and tick<TURN_TICKS+12 else 0.0
		var previous := m.winter_slip
		m.advance(DT,turn,false,speed>40.0 and tick<24)
		var slip := absf(m.winter_slip)
		peak = maxf(peak,slip)
		# Measure the observable angle between the chassis and the velocity,
		# including the existing arcade tyre response as well as rear slip.
		peak_angle = maxf(peak_angle,absf(m.heading+asin(m.lateral/m.speed)))
		max_offset = maxf(max_offset,absf(m.x-m.path.centre(m.distance)))
		check(slip<deg_to_rad(3.73) and absf(m.winter_slip-previous)<deg_to_rad(1.0),"bounded, progressive slide")
		check(not m.at_edge and m.wall_speed==0.0 and m.weather.rain==0.0,"winter stays on the road without rain")
		if tick==TURN_TICKS-1:
			entry_velocity = m.lateral*side
			check(entry_velocity>0.0 and m.winter_slip*side<=0.0,"chassis leads the direction of travel")
		if tick>=TURN_TICKS and slip>0.001:
			recovery = tick+1-TURN_TICKS
	check(absf(m.winter_slip)<0.001 and absf(m.lateral)<0.25,"straighten within one second")
	return {"peak":rad_to_deg(peak),"angle":rad_to_deg(peak_angle),"recovery":recovery*DT,
		"velocity":entry_velocity,"offset":max_offset}


func _initialize() -> void:
	dry_reference(Profile.ALPINE,Vector4(0.404392,6.204265,3.419075,-0.248727),
		Vector4(2.343926,30.527897,0.021890,-0.001799))
	dry_reference(Profile.JAPAN,Vector4(0.404392,6.204267,3.419075,-0.248724),
		Vector4(2.367401,30.203041,0.017650,-0.001544))
	var dry := stop_distance(Profile.ALPINE,false)
	var wet := stop_distance(Profile.ALPINE,true)
	var snow := stop_distance(Profile.WINTER,false)
	check(absf(wet/dry-1.0746)<0.001,"WEATHER-01 wet stopping distance")
	check(snow>wet and snow<dry*1.35,"progressive winter braking")
	print("STOP 100-0 dry %.3f m wet %.3f m (+%.2f%%) winter %.3f m" % [dry,wet,100.0*(wet/dry-1.0),snow])
	for side in [-1.0,1.0]:
		var free := snow_turn(side,false)
		var caught := snow_turn(side,true)
		var heavy := snow_turn(side,false,"factory",true)
		var better := snow_turn(side,false,"slick")
		check(free.peak>2.0 and free.peak<3.0 and free.angle>10.0 and free.angle<12.5,"visible, gentle oversteer")
		check(free.recovery<0.85 and caught.recovery<0.35 and caught.offset<free.offset,"counter-steer catches slide sooner")
		check(heavy.peak>free.peak*1.10 and heavy.velocity<free.velocity,"snowfall changes yaw and lateral traction")
		check(better.peak<free.peak and better.velocity>free.velocity*1.15,"upgraded tyres retain grip advantage")
		check(snow_turn(side,true,"factory",false,7.0).peak==0.0,"no low-speed slide")
		check(snow_turn(side,true,"factory",true,45.0).angle<14.0,"high-speed braking remains recoverable")
		print("SNOW side %d rear slip %.2f deg (heavy %.2f), total %.2f deg, release %.3f s, counter %.3f s" %
			[side,free.peak,heavy.peak,free.angle,free.recovery,caught.recovery])
	if not failed:
		print("HANDLING_TEST_OK")
	quit(1 if failed else 0)
