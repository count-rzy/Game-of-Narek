extends Node3D

const Vehicle = preload("../art/traffic_car.gd")
const Profile = preload("../world/profile.gd")
const Motion = preload("motion.gd")
const Ledger = preload("../economy/ledger.gd")
const SPEED := 15.0
const CONTACT_Z := 4.45
const CONTACT_X := 1.94
const HARD_REAR := 15.5
const HARD_SIDE := 8.5
const POOL_SIZE := 6
const VIEW_AHEAD := 365.0
const RECYCLE_AHEAD := VIEW_AHEAD+30.0
# Even cars in opposite lanes must leave time and road for a lane change.
# The winter route gets a little extra headway for its weaker braking.
const MIN_HEADWAY := 120.0
const FOLLOW_SECONDS := 5.0
const FOLLOW_BRAKE := 2.8
const FOLLOW_RESERVE := 6.0

var vehicles: Array[Vehicle] = []
var path := Profile.new()
var next_number := 0
var density := 0.0


func _ready() -> void:
	for i in POOL_SIZE:
		var car := Vehicle.new()
		car.build(i%4)
		vehicles.append(car)
		add_child(car)
	reset()


func reset(route := Profile.ALPINE) -> void:
	path = Profile.new(route)
	next_number = vehicles.size()
	density = 0.0
	var first_lane := -1 if route==Profile.JAPAN else 1
	for i in vehicles.size():
		# The first encounters stay familiar; slight variation appears farther away.
		var warmup := 0.0 if i<2 else 0.28
		vehicles[i].place(133.0+232.0*i-6.0*i*i,
			first_lane if i%2==0 else -first_lane,_cruise(i,warmup,vehicles[i].is_delivery))


func _fraction(number: int, channel: int) -> float:
	# Stable pseudo-random schedule. Resetting the run repeats the same traffic.
	return float(posmod(hash(Vector3i(number,path.route,channel)),65536))/65535.0


func _headway() -> float:
	return MIN_HEADWAY+12.0 if path.route==Profile.WINTER else MIN_HEADWAY


func _cruise(number: int, level: float, delivery: bool) -> float:
	# A slower delivery truck or a brisk saloon feels different from a fixed
	# line of obstacles, while the first minutes retain the original cruise.
	var variation := _fraction(number,37)
	var target := lerpf(10.5,19.0,variation) if delivery else lerpf(15.0,24.5,variation)
	return lerpf(SPEED,target,level)


func _lane_after(lane: int, number: int, level: float) -> int:
	# Later, don't let players simply memorize L/R/L/R: some cars share a lane.
	# Every placement still has a full longitudinal safety gap.
	return lane if _fraction(number,91)<0.10*level else -lane


func _spacing(number: int, level: float) -> float:
	# Ease from ~230 m toward a denser, bounded stream. These are spawn gaps;
	# adaptive following also protects them as different-speed cars converge.
	var wide := lerpf(208.0,234.0,_fraction(number,12))
	var busy := _headway()+lerpf(5.0,23.0,_fraction(number,12))
	return lerpf(wide,busy,level)


func _recycle(d: float) -> void:
	var first := vehicles.front() as Vehicle
	var last := vehicles.back() as Vehicle
	if first.distance<d-16.0:
		vehicles.pop_front()
		# Never teleport an actor into the camera's visible traffic range.
		var cruise := _cruise(next_number,density,first.is_delivery)
		var closing := maxf(0.0,last.speed-cruise)
		var room := _headway()+closing*closing/(2.0*FOLLOW_BRAKE)+FOLLOW_RESERVE+3.0
		var spacing := maxf(_spacing(next_number,density),room)
		var spawn := maxf(last.distance+spacing,d+RECYCLE_AHEAD)
		first.place(spawn,_lane_after(last.lane,next_number,density),cruise)
		vehicles.push_back(first)
		next_number += 1
	elif first.distance>d+644:
		# A parked player can wait indefinitely without emptying the road.
		# Spawn the replacement behind the stream, but still off camera.
		vehicles.pop_back()
		last.place(first.distance-250.0,_lane_after(first.lane,next_number,density),_cruise(next_number,density,last.is_delivery))
		vehicles.push_front(last)
		next_number += 1


func _advance_stream(dt: float) -> void:
	# Update from the leader backward: all cars remain in longitudinal order
	# with a clear maneuvering interval, independent of their lane. No sudden
	# lane changes, teleporting in view, or two vehicles abreast blocking a road.
	var leader: Vehicle = null
	for i in range(vehicles.size()-1,-1,-1):
		var other := vehicles[i]
		var goal := other.cruise_speed
		if leader!=null:
			# Look ahead before slowing: the faster car eases into its queue,
			# rather than snapping its position to match its predecessor.
			var available := leader.distance-other.distance-_headway()
			goal = minf(goal,leader.speed+maxf(0.0,available-FOLLOW_RESERVE)/FOLLOW_SECONDS)
		other.speed = move_toward(other.speed,goal,dt*(0.85 if goal>other.speed else FOLLOW_BRAKE))
		if leader!=null:
			# Absolute invariant for the final numerical step; normally the
			# anticipatory controller reaches its matching speed well before it.
			other.speed = minf(other.speed,maxf(0.0,(leader.distance-other.distance-_headway())/dt))
		other.distance += other.speed*dt
		leader = other


func advance(dt: float, m: Motion, ledger: Ledger) -> void:
	if dt<=0.0:
		return
	# Count actual movement, never parked or paused wall-clock time.
	density = maxf(smoothstep(450.0,4800.0,m.distance),smoothstep(25.0,155.0,ledger.moving_seconds))
	_advance_stream(dt)
	_recycle(m.distance)
	var other := vehicles.front() as Vehicle
	var gap := other.distance-m.distance
	if gap>CONTACT_Z+3.0:
		other.touched = false
		other.closest = INF
	if other.passed and gap>CONTACT_Z+3.0:
		other.passed = false
	if absf(gap)>CONTACT_Z+2.0 or other.passed:
		return
	var t := path.locate(m.distance)
	var slope := Profile.slope(path.bend,t)
	var delta := m.x-Profile.sample(path.bend,t)-path.lane*other.lane
	var clearance := absf(delta)-CONTACT_X
	if absf(gap)<=CONTACT_Z:
		other.closest = minf(other.closest,clearance)
		if clearance<=0.0:
			var side := -1 if delta>0 else 1
			var closing := maxf(0.0,m.speed-other.speed)
			var sideways := maxf(0.0,(m.lateral-slope*m.speed)*side)
			var rear := gap>CONTACT_Z-1.0
			if not other.touched:
				other.touched = true
				var strength := closing if rear else sideways
				ledger.impact(side,strength,strength>=(HARD_REAR if rear else HARD_SIDE))
			if rear:
				m.distance = other.distance-CONTACT_Z-0.02
				m.speed = minf(m.speed,maxf(0.0,other.speed-2.0))
			else:
				# Deflect a side scrape back into the available lane.
				var limit := path.edge-Motion.HALF_CAR
				var centre := Profile.sample(path.bend,t)
				m.x = clampf(m.x-side*(0.03-clearance),centre-limit,centre+limit)
				m.lateral -= side*sideways
				m.speed = maxf(0.0,m.speed-dt*5.0)
	elif gap < -CONTACT_Z:
		other.passed = true
		if not other.rewarded and not other.touched and other.closest>0.0 and other.closest<=0.95 and m.speed*3.6>=75:
			other.rewarded = true
			ledger.close_pass()


func sync(origin: int, d: float) -> void:
	for other in vehicles:
		var gap := other.distance-d
		other.visible = gap>-12 and gap<VIEW_AHEAD
		if not other.visible:
			continue
		var t := path.locate(other.distance)
		var h := path.height_at(other.distance)
		other.position = Vector3(Profile.sample(path.bend,t)+other.lane*path.lane,h,origin*Profile.SPAN-other.distance)
		other.rotation = Vector3(atan(Profile.slope(path.rise,t)),-atan(Profile.slope(path.bend,t)),0.0)
		if gap<48:
			other.pose()
