extends SceneTree
## Headless deterministic traffic challenge regression; full scene input is
## exercised separately by drive_test.gd and routes_test.gd.
const Traffic = preload("res://driving/traffic.gd")
const Motion = preload("res://driving/motion.gd")
const Ledger = preload("res://economy/ledger.gd")
const Profile = preload("res://world/profile.gd")
const DT := 1.0/60.0
var failed := false
var traffic: Traffic


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL DIFFICULTY ",label)


func signature() -> Array:
	var result := []
	for car in traffic.vehicles:
		result.append([car.distance,car.lane,car.speed,car.cruise_speed])
	return result


func check_schedule(route: int) -> void:
	traffic.reset(route)
	var initial := signature()
	check(traffic.density==0.0 and initial[0][2]==15.0 and initial[1][2]==15.0,
		"beginner encounters retain original speed")
	var early_total := 0.0
	var late_total := 0.0
	var low := INF
	var high := -INF
	var repeats := 0
	var early_lane := 1
	var late_lane := 1
	for n in 220:
		early_total += traffic._spacing(n,0.0)
		var late := traffic._spacing(n,1.0)
		late_total += late
		var minimum := traffic._headway()
		check(late>=minimum,"planned spacing above route headway")
		var van_speed := traffic._cruise(n,1.0,true)
		var car_speed := traffic._cruise(n,1.0,false)
		low = minf(low,van_speed)
		high = maxf(high,car_speed)
		check(van_speed>=10.5 and car_speed<=24.5 and car_speed>van_speed,
			"bounded diverse speeds by vehicle class")
		check(traffic._cruise(n,0.0,true)==15.0 and traffic._cruise(n,0.0,false)==15.0,
			"early cruise constant")
		var next_early := traffic._lane_after(early_lane,n,0.0)
		var next_late := traffic._lane_after(late_lane,n,1.0)
		check(next_early==-early_lane,"early lane sequence predictable")
		if next_late==late_lane:
			repeats+=1
		early_lane=next_early
		late_lane=next_late
	check(late_total<early_total*0.69,"late spawn spacing at least 31% tighter")
	check(high-low>12.0 and repeats>3 and repeats<40,"hard phase speed variation and irregular lanes")
	traffic.density = 1.0
	traffic.reset(route)
	check(traffic.density==0.0 and initial==signature(),"reset is deterministic and resets difficulty")
	print("route %d: planned gap %.1f -> %.1f m; advanced speeds %.1f–%.1f km/h; %d same-lane placements/220" %
		[route,early_total/220,late_total/220,low*3.6,high*3.6,repeats])


func check_idle(route: int) -> void:
	traffic.reset(route)
	var m := Motion.new(route)
	var ledger := Ledger.new()
	ledger.begin()
	var nodes := traffic.get_child_count()
	var pool := traffic.vehicles.duplicate()
	for i in 6000:
		var old_positions := {}
		for car in traffic.vehicles:
			old_positions[car] = car.distance
		traffic.advance(DT,m,ledger)
		for car in traffic.vehicles:
			var previous: float = old_positions[car]
			if absf(car.distance-previous)>1.0:
				check(previous>=Traffic.VIEW_AHEAD and car.distance>=Traffic.VIEW_AHEAD,
					"parked recycling stays beyond camera")
			if failed:
				return
	check(traffic.density==0.0 and ledger.balance==0 and ledger.hits==0,
		"parked player accumulates no difficulty, money or damage")
	check(nodes==traffic.get_child_count() and pool.size()==Traffic.POOL_SIZE,
		"fixed actor pool while parked")


func drive(route: int) -> void:
	traffic.reset(route)
	var m := Motion.new(route)
	var ledger := Ledger.new()
	ledger.restoration=2
	ledger.begin()
	m.configure(ledger.installed,ledger.restoration)
	var lane := -1 if route==Profile.JAPAN else 1
	var aim := m.x
	var limit_speed := 50.0 if route==Profile.ALPINE else 28.0
	var offset := m.path.lane*0.95
	var gas := true
	var overwrites := 0
	var late_passes := 0
	var early_passes := 0
	var min_gap := INF
	var max_decel := 0.0
	var nodes := traffic.get_child_count()
	var pool := traffic.vehicles.duplicate()
	var target := 11000.0
	for tick in 40000:
		var approaching = traffic.vehicles.front()
		for actor in traffic.vehicles:
			if not actor.passed and actor.distance-m.distance>=-Traffic.CONTACT_Z:
				approaching=actor
				break
		var gap: float = approaching.distance-m.distance
		if approaching.lane==lane and gap<maxf(95.0,m.speed*2.5):
			lane=-lane
		aim=move_toward(aim,lane*offset,2.1*DT)
		var error := m.path.centre(m.distance+m.speed*0.48)+aim-m.x-m.lateral*0.48-m.steer*0.55
		var turn := int(error>0.23)-int(error< -0.23)
		if m.speed<limit_speed-0.7:
			gas=true
		elif m.speed>limit_speed+0.7:
			gas=false
		var old_distance := m.distance
		var old_state := {}
		for actor in traffic.vehicles:
			old_state[actor]=[actor.distance,actor.speed,actor.lane,actor.passed]
		m.advance(DT,turn,gas,false)
		ledger.advance(DT,m.distance-old_distance,m.speed)
		traffic.advance(DT,m,ledger)
		if ledger.hits!=0 or m.at_edge:
			check(false,"safe digital lane changes at %.1f m on route %d (hits %d, edge %s)" %
				[m.distance,route,ledger.hits,str(m.at_edge)])
			return
		var prev := -INF
		for actor in traffic.vehicles:
			min_gap=minf(min_gap,actor.distance-prev)
			check(actor.distance-prev>=traffic._headway()-0.001,"minimum physical maneuvering interval")
			prev=actor.distance
			var old: Array=old_state[actor]
			if absf(actor.distance-old[0])>1.0:
				overwrites+=1
				# A passed car may disappear behind the camera, and every
				# replacement must appear well beyond the visible horizon.
				var before: float=old[0]-old_distance
				check(before<=-12 or before>=Traffic.VIEW_AHEAD,"existing actor not recycled in sight")
				check(actor.distance-m.distance>=Traffic.RECYCLE_AHEAD-0.001,"new actor not spawned in sight")
			else:
				check(actor.lane==old[2],"no sudden AI lane changes")
				max_decel=maxf(max_decel,(old[1]-actor.speed)/DT)
				if actor.passed and not old[3]:
					if m.distance<2000.0:
						early_passes+=1
					elif m.distance>=6000.0:
						late_passes+=1
			if failed:
				return
		if m.distance>=target:
			break
	check(m.distance>=target and traffic.density>0.99 and overwrites>18,
		"long challenging route reaches full difficulty while recycling")
	check(ledger.hits==0 and ledger.condition==100,"safe full-difficulty run")
	check(early_passes>=2 and late_passes>=10,"meaningful overtaking along whole run")
	check(nodes==traffic.get_child_count() and traffic.vehicles.size()==pool.size(),
		"bounded pool throughout long drive")
	for actor in traffic.vehicles:
		check(actor in pool,"recycle existing nodes only")
	# Match real driver capabilities: no brake spikes in the continuous stream.
	check(max_decel<=Traffic.FOLLOW_BRAKE+0.01,"continuous traffic speed changes")
	print("route %d: %.1f m, early passes=%d, late passes=%d, recycle=%d, min gap %.2f m, largest slowdown %.2f m/s²" %
		[route,m.distance,early_passes,late_passes,overwrites,min_gap,max_decel])


func check_collision_speed() -> void:
	# Same player speed and position, different closing speeds. A fast car
	# produces a soft impact; a slow road user makes the same mistake critical.
	for speed in [20.0,10.5]:
		traffic.reset(Profile.ALPINE)
		var m := Motion.new()
		m.x=m.path.lane
		m.speed=30.0
		var ledger := Ledger.new()
		ledger.begin()
		traffic.vehicles.front().place(3.9,1,speed)
		traffic.advance(DT,m,ledger)
		check(ledger.hits==1,"relative-speed impact registered")
		check((ledger.condition==0)==(speed<15.0),"actual closing speed determines crash")
		check(m.speed<=speed-2.0+0.001,"rear contact matches actual traffic speed")


func run() -> void:
	traffic=Traffic.new()
	root.add_child(traffic)
	await process_frame
	for route in [Profile.ALPINE,Profile.WINTER,Profile.JAPAN]:
		check_schedule(route)
		if not failed:
			check_idle(route)
		if not failed:
			drive(route)
		if failed:
			break
	if not failed:
		check_collision_speed()
	traffic.queue_free()
	await process_frame
	if not failed:
		print("DIFFICULTY_TEST_OK")
	quit(1 if failed else 0)
