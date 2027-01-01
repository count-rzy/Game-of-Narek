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

var vehicles: Array[Vehicle] = []
var path := Profile.new()
var next_number := 0


func _ready() -> void:
	for i in 6:
		var car := Vehicle.new()
		car.build(i%4)
		vehicles.append(car)
		add_child(car)
	reset()


func reset(route := Profile.ALPINE) -> void:
	path = Profile.new(route)
	next_number = vehicles.size()
	var first_lane := -1 if route==Profile.JAPAN else 1
	for i in vehicles.size():
		vehicles[i].place(133.0+232.0*i-6.0*i*i,first_lane if i%2==0 else -first_lane)


func _recycle(d: float) -> void:
	var first := vehicles.front() as Vehicle
	var last := vehicles.back() as Vehicle
	if first.distance<d-16.0:
		vehicles.pop_front()
		var spacing := roundi(lerpf(210,132,density))+posmod(hash(next_number),26)
		first.place(last.distance+spacing,-last.lane)
		vehicles.push_back(first)
		next_number += 1
	elif first.distance>d+644:
		# A parked player can wait indefinitely without emptying the road.
		vehicles.pop_back()
		last.place(first.distance-250,-first.lane)
		vehicles.push_front(last)


var density := 0.0


func advance(dt: float, m: Motion, ledger: Ledger) -> void:
	density = smoothstep(0.0,100.0,ledger.moving_seconds)
	for other in vehicles:
		other.distance += SPEED*dt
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
			var closing := maxf(0.0,m.speed-SPEED)
			var sideways := maxf(0.0,(m.lateral-slope*m.speed)*side)
			var rear := gap>CONTACT_Z-1.0
			if not other.touched:
				other.touched = true
				var strength := closing if rear else sideways
				ledger.impact(side,strength,strength>=(HARD_REAR if rear else HARD_SIDE))
			if rear:
				m.distance = other.distance-CONTACT_Z-0.02
				m.speed = minf(m.speed,SPEED-2.0)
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
		other.visible = gap>-12 and gap<365
		if not other.visible:
			continue
		var t := path.locate(other.distance)
		var h := path.height_at(other.distance)
		other.position = Vector3(Profile.sample(path.bend,t)+other.lane*path.lane,h,origin*Profile.SPAN-other.distance)
		other.rotation = Vector3(atan(Profile.slope(path.rise,t)),-atan(Profile.slope(path.bend,t)),0.0)
		if gap<48:
			other.pose()
