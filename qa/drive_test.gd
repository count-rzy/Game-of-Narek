extends SceneTree
## Run with --path project --script ../qa/drive_test.gd. Optional -- --capture.
const Profile = preload("res://world/profile.gd")
const Motion = preload("res://driving/motion.gd")
var game
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL: ",message)
		failed = true


func touch(index: int, button: String, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = game.hud.buttons[button].get_center()
	event.pressed = pressed
	root.push_input(event,true)


func tick(frames: int) -> void:
	for i in frames:
		game._physics_process(1.0/60.0)


func capture(label: String) -> void:
	if not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	var target := ProjectSettings.globalize_path("res://../build/progression/"+label+".png")
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	check(root.get_texture().get_image().save_png(target)==OK,"capture "+label)


func run() -> void:
	game = load("res://drive.tscn").instantiate()
	game.profile_path = "" # Do not touch a player's wallet.
	root.add_child(game)
	game.set_physics_process(false)
	# Let the OS deliver initial focus and resize events before the first touch.
	for frame in 12:
		await process_frame
	check(game.in_garage and game.stopped,"garage first")
	tick(180)
	check(game.ledger.balance==0 and game.motion.distance==0,"idle garage")
	await capture("garage")
	game.restart()
	await capture("start")
	touch(1,"gas",true)
	tick(150)
	var speed: float = game.motion.speed
	var x: float = game.motion.x
	touch(2,"left",true)
	tick(17)
	check(game.motion.speed>speed and game.motion.x<x-0.1,"two simultaneous contacts")
	touch(2,"left",false)
	tick(90)
	check(game.motion.speed>speed and absf(game.motion.steer)<0.001,"release steering only")
	await capture("drive")
	touch(1,"gas",false)
	touch(3,"brake",true)
	tick(6)
	check(game.motion.braking,"brake signal")
	await capture("brake")
	tick(240)
	check(game.motion.speed==0.0,"full stop")
	touch(3,"brake",false)
	touch(4,"gas",true)
	tick(60)
	touch(5,"pause",true)
	var d: float = game.motion.distance
	tick(60)
	check(game.stopped and game.motion.distance==d,"pause freezes progress")
	touch(6,"continue",true)
	tick(60)
	check(not game.stopped and game.motion.speed<6,"resume clears stale throttle")
	touch(0,"end",true)
	check(game.stopped and not game.ledger.result.is_empty(),"manual finish")
	var cash: int = game.ledger.balance
	tick(120)
	touch(0,"continue",true)
	check(game.ledger.balance==cash and game.ledger.earned==0,"no payout on results or restart")
	check(game.motion.distance==0 and game.motion.speed==0,"restart")
	touch(1,"gas",true)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.stopped and game.hud.fingers.is_empty(),"focus loss pauses and releases touches")
	touch(0,"continue",true)
	touch(1,"gas",true)
	touch(2,"right",true)
	tick(120)
	check(game.motion.at_edge and game.motion.x<Profile.EDGE,"edge limit")
	check(game.ledger.hits==1 and game.ledger.condition<100 and not game.stopped,"one sustained wall strike")
	await capture("scrape")
	touch(2,"right",false)
	touch(2,"left",true)
	tick(46)
	check(game.motion.x<4.0 and not game.motion.at_edge,"counter-steer off shoulder")
	touch(0,"pause",true)
	touch(0,"repair",true)
	check(game.ledger.condition==100,"repair after wall")
	game.restart()
	await check_economy()
	check_physics()
	check_seams()
	game.ledger.restoration = 2
	game.restart()
	await long_run()
	if not failed:
		print("DRIVE_TEST_OK")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.30).timeout
	quit(1 if failed else 0)


func check_physics() -> void:
	var m := Motion.new()
	var dt := 1.0/60
	var seconds := 0.0
	while m.speed*3.6<100 and seconds<15:
		m.advance(dt,0,true,false)
		seconds += dt
	check(seconds>3 and seconds<9 and m.gear>=3,"acceleration and shifting")
	var d := m.distance
	var coast: float = m.speed
	for j in 260:
		m.advance(dt,0,false,true)
		check(m.speed<=coast,"brake monotonically slows")
		coast = m.speed
	var stop := m.distance-d
	print("0-100: %.2f s, 100-0: %.2f m" % [seconds,stop])
	check(stop>25 and stop<50 and m.speed==0.0,"braking distance")
	check(absf(m.pitch)<0.001 and absf(m.roll)<0.001,"suspension settles")
	var asphalt := Motion.new()
	var gravel := Motion.new()
	asphalt.speed = 30
	gravel.speed = 30
	gravel.x = 4.56
	for j in 15:
		asphalt.advance(dt,-1,false,false)
		gravel.advance(dt,-1,false,false)
	check(gravel.speed<asphalt.speed and absf(gravel.lateral)<absf(asphalt.lateral),"gravel changes grip and resistance")
	check(absf(asphalt.roll)>0.005,"steering loads suspension")
	check(absf(asphalt.lateral)>0.0,"car turns")
	var previous := asphalt.lateral
	asphalt.advance(dt,1,false,false)
	check(absf(asphalt.lateral-previous)<0.35,"no instantaneous lateral reversal")


func check_seams() -> void:
	# Exercise a thousand kilometres of spline joins without storing the route.
	for i in 10000:
		for axis in 2:
			var a := Profile.coefficients(i,axis)
			var b := Profile.coefficients(i+1,axis)
			if absf(Profile.sample(a,1.0)-Profile.sample(b,0.0))>0.00002 or absf(Profile.slope(a,1.0)-Profile.slope(b,0.0))>0.00001:
				check(false,"spline seam at "+str(i))
				return
	print("Continuous position and tangent: 10000 joins")


func long_run() -> void:
	var nodes: int = get_node_count()
	var pool_ids := []
	for slot in game.road.slots:
		pool_ids.append(slot.get_instance_id())
	var edge_hits := 0
	var max_error := 0.0
	var previous := 0
	var old_finish := false
	var steering := 0
	var lane := 1
	var aim := 2.4
	var encounters := 0
	var guide := Profile.new()
	var max_recycle_us := 0
	touch(0,"gas",true)
	for i in 35000:
		var m: Motion = game.motion
		# Digital steering only. Aim down the lane, allowing for inertia.
		var horizon := 0.48
		var other = game.traffic.vehicles.front()
		var gap: float = other.distance-m.distance
		if gap<124.0 and lane==other.lane:
			lane = -other.lane
			encounters += 1
		aim = move_toward(aim,lane*2.4,2.2/60.0)
		var desired := guide.centre(m.distance+m.speed*horizon)+aim
		var error := desired-m.x-m.lateral*0.48-m.steer*0.55
		var turn := int(error>0.31)-int(error< -0.31)
		if turn!=steering:
			touch(1,"right" if turn>0 else "left",turn!=0)
			steering = turn
		var old_camera: Vector3 = game.camera.position
		var tick_start := Time.get_ticks_usec()
		tick(1)
		var tick_us := Time.get_ticks_usec()-tick_start
		if m.at_edge:
			edge_hits += 1
		if game.stopped:
			check(false,"unexpected crash at "+str(m.distance))
			return
		# Measure settled lane tracking only during the actual overtake.
		if absf(gap)<10:
			max_error = maxf(max_error,absf(m.x-guide.centre(m.distance)-lane*2.4))
		if m.distance>=1200 and not old_finish:
			check(not game.stopped,"keep driving past former finish")
			old_finish = true
			await capture("km-1-2")
		if game.road.origin!=previous:
			max_recycle_us = maxi(max_recycle_us,tick_us)
			var pos: Vector3 = game.camera.position-Vector3.BACK*Profile.SPAN
			check(old_camera.distance_to(pos)<1.4,"camera continuous across rebase")
			previous = game.road.origin
			for n in range(previous-1,previous+9):
				var slot = game.road.slots[posmod(n,10)]
				check(slot.index==n and slot.position.z==(previous-n)*100,"no missing or overlapping slot")
			check(get_node_count()==nodes,"bounded node count")
			if previous==24:
				touch(4,"pause",true)
				var paused_d := m.distance
				tick(100)
				check(paused_d==m.distance,"pause after recycling")
				touch(4,"continue",true)
				touch(0,"gas",true)
		if i==520:
			await capture("bend")
		if m.distance>=20000:
			break
	for slot in game.road.slots:
		check(slot.get_instance_id() in pool_ids,"same sector nodes reused")
	print("Route %.1f m in %.1f s, edge frames %d, lane deviation %.2f m, nodes %d, longest CPU boundary tick %d us" % [game.motion.distance,game.motion.elapsed,edge_hits,max_error,nodes,max_recycle_us])
	check(game.motion.distance>=20000 and old_finish and previous==200,"200 consecutive sectors")
	check(edge_hits==0,"long drive without hitting edge")
	check(max_error<2.4 and encounters>80 and game.ledger.hits==0,"safe lane changes through traffic")
	print("Lane changes: ",encounters,"  credits ",game.ledger.earned)
	await capture("km-20")
	touch(3,"end",true)
	touch(3,"continue",true)
	check(not game.stopped and game.motion.distance==0.0 and game.road.origin==0,"restart after 20 km")
	check(get_node_count()==nodes and game.road.slots[0].index==0,"restore initial pool")


func check_economy() -> void:
	var path := "res://../build/qa-wallet-%d-" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../build"))
	var wallet := preload("res://economy/ledger.gd").new()
	wallet.open(path)
	wallet.balance = 10
	wallet.begin()
	var dt := 1.0/60
	for i in 59:
		wallet.advance(dt,0.1,6)
	check(wallet.balance==10,"no early coin")
	for i in 120:
		wallet.advance(dt,0.0,0.0)
	wallet.advance(dt,0.1,6)
	check(wallet.balance==11,"fraction survives standing still")
	for i in 540:
		wallet.advance(dt,0.2,12)
	for i in 300:
		wallet.advance(dt,0.0,0.0)
	wallet.impact(-1,25,true)
	check(wallet.balance==10 and wallet.lost==10 and wallet.runs==0,"only current income lost")
	var restored := preload("res://economy/ledger.gd").new()
	restored.open(path)
	check(restored.condition==0,"wreck retained in garage")
	restored.begin()
	check(restored.balance==10 and restored.condition==30,"disk restore and emergency recovery")
	check(restored.repair() and not restored.repair() and restored.balance==3,"charge once for repairs")
	for i in 180:
		restored.advance(dt,0.6,36)
	check(restored.fast==1 and restored.base==3 and restored.balance==7,"speed tier")
	restored.bank(499)
	var saved := preload("res://economy/ledger.gd").new()
	saved.open(path)
	check(saved.balance==7 and saved.condition==100,"reload repaired state")
	for i in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+str(i)+".cfg"))
	var ledger = game.ledger
	ledger.balance += 40
	game.restart()
	var before: int = ledger.balance
	tick(180)
	check(ledger.balance==before,"no idle money")
	touch(0,"gas",true)
	tick(126)
	touch(1,"pause",true)
	var at_pause: int = ledger.balance
	tick(240)
	check(at_pause==before+2 and ledger.balance==at_pause,"pause freezes income")
	await capture("pause")
	touch(1,"continue",true)
	touch(0,"gas",true)
	tick(240)
	await capture("approach")
	tick(990)
	check(game.stopped and ledger.result=="Авария" and ledger.condition==0,"fast collision ends run")
	var after: int = ledger.balance
	await capture("crash")
	tick(240)
	check(after==ledger.balance and after==before and ledger.lost==ledger.earned and ledger.lost>0,"crash forfeits exactly one run")
	touch(0,"repair",true)
	check(ledger.condition==100 and ledger.balance==after-10,"repair on result screen")
	touch(0,"continue",true)
	# Approach the same van at a small closing speed.
	var van = game.traffic.vehicles.front()
	van.distance = 4.48
	game.motion.speed = 20.0
	tick(6)
	check(not game.stopped and ledger.hits==1 and ledger.condition<100,"slow rear impact")
	var health: int = ledger.condition
	game.restart()
	check(ledger.condition==health,"damage survives new run")
	check(ledger.repair(),"repair slow impact")
	van = game.traffic.vehicles.front()
	van.distance = 5.0
	game.motion.x = 0.05
	game.motion.speed = 32.0
	tick(58)
	check(ledger.passes==3 and ledger.hits==0,"close pass earns once")
	await capture("pass")
	tick(60)
	check(ledger.passes==3,"no repeat for same pass")
	van.distance = game.motion.distance+8.0
	game.traffic.advance(dt,game.motion,ledger)
	van.distance = game.motion.distance+4.5
	tick(60)
	check(ledger.passes==3,"overtaking same vehicle twice cannot farm credits")
	game.restart()
	game.motion.speed = 40.0
	game.motion.lateral = -10.0
	game.motion.x = -4.6
	tick(1)
	check(game.stopped and ledger.condition==0 and game.crash_active,"hard side impact ends drive and plays cinematic")
	tick(140)
	check(not game.crash_active and game.hud.paused,"hard wall results after cinematic")
	game.restart()
	check(ledger.repair(),"restore after hard wall")
	if not failed:
		print("ECONOMY_COLLISIONS_OK")
