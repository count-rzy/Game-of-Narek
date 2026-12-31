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
	var target := ProjectSettings.globalize_path("res://../build/stage-02/"+label+".png")
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	check(root.get_texture().get_image().save_png(target)==OK,"capture "+label)


func run() -> void:
	game = load("res://drive.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	# Let the OS deliver initial focus and resize events before the first touch.
	for frame in 12:
		await process_frame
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
	touch(0,"restart",true)
	check(game.motion.distance==0 and game.motion.speed==0,"restart")
	touch(1,"gas",true)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.stopped and game.hud.fingers.is_empty(),"focus loss pauses and releases touches")
	touch(0,"continue",true)
	touch(1,"gas",true)
	touch(2,"right",true)
	tick(120)
	check(game.motion.at_edge and game.motion.x<Profile.EDGE,"edge limit")
	touch(2,"right",false)
	touch(2,"left",true)
	tick(46)
	check(game.motion.x<4.0 and not game.motion.at_edge,"counter-steer off shoulder")
	game.restart()
	check_physics()
	check_seams()
	await long_run()
	if not failed:
		print("DRIVE_TEST_OK")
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
	var guide := Profile.new()
	var max_recycle_us := 0
	touch(0,"gas",true)
	for i in 35000:
		var m: Motion = game.motion
		# Digital steering only. Aim down the lane, allowing for inertia.
		var horizon := 0.48
		var desired := guide.centre(m.distance+m.speed*horizon)+2.4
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
		max_error = maxf(max_error,absf(m.x-guide.centre(m.distance)-2.4))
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
	check(max_error<2.4,"stay in the right lane through bends")
	await capture("km-20")
	touch(3,"restart",true)
	check(not game.stopped and game.motion.distance==0.0 and game.road.origin==0,"restart after 20 km")
	check(get_node_count()==nodes and game.road.slots[0].index==0,"restore initial pool")
