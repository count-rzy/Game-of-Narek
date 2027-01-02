extends SceneTree
## --path project --script ../qa/routes_test.gd [-- --capture]
const Profile = preload("res://world/profile.gd")
const Motion = preload("res://driving/motion.gd")
const Ledger = preload("res://economy/ledger.gd")
const DT := 1.0/60.0
const TARGET := 2000.0
var game
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ROUTES ",label)


func capture(label: String) -> void:
	if not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	var target := ProjectSettings.globalize_path("res://../build/routes/"+label+".png")
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	check(root.get_texture().get_image().save_png(target)==OK,"capture "+label)


func contact(index: int, key: String, down: bool) -> Vector2:
	var ui = game.shop if game.in_garage else game.hud
	if not ui.buttons.has(key):
		check(false,"missing button "+key)
		return Vector2.ZERO
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = ui.buttons[key].get_center()
	event.pressed = down
	root.push_input(event,true)
	return event.position


func tap(key: String) -> void:
	# The press may change scenes, so release at the original touch position.
	var release := InputEventScreenTouch.new()
	release.position = contact(0,key,true)
	release.index = 0
	release.pressed = false
	root.push_input(release,true)
	for i in 3:
		await process_frame


func braking_distance(route: int) -> float:
	var m := Motion.new(route)
	m.speed = 100.0/3.6
	for i in 480:
		m.advance(DT,0,false,true)
		if m.speed==0:
			return m.distance
	check(false,"car did not stop")
	return INF


func check_routes() -> void:
	var dry := braking_distance(Profile.ALPINE)
	var winter := braking_distance(Profile.WINTER)
	print("100-0 km/h dry %.2f m, winter %.2f m" % [dry,winter])
	check(winter>dry,"longer winter braking distance")
	var street := Motion.new(Profile.JAPAN)
	street.x = 2.48
	street.speed = 20.0
	street.lateral = 4.0
	street.advance(DT,1,false,false)
	check(street.at_edge and street.wall_side==1,"Japanese curb contact")
	check(is_equal_approx(street.x-street.path.centre(street.distance),3.53-Motion.HALF_CAR),"narrow collision boundary")
	for route in [Profile.WINTER,Profile.JAPAN]:
		for axis in 2:
			for i in range(-1,1000):
				var a := Profile.coefficients(i,axis,route)
				var b := Profile.coefficients(i+1,axis,route)
				if absf(Profile.sample(a,1.0)-Profile.sample(b,0.0))>0.00003 or absf(Profile.slope(a,1.0)-Profile.slope(b,0.0))>0.00001:
					check(false,"spline seam on route %d at sector %d" % [route,i])
					return


func drive(label: String) -> void:
	# Only steer and accelerate through touch input, with a little room at the curb.
	var m: Motion = game.motion
	var lane := 1 if m.x>0 else -1
	var aim := m.x
	var offset := m.path.lane*0.90
	var steering := 0
	var gas := false
	var passed := 0
	var sector := 0
	var nodes := get_node_count()
	var bend_shot := false
	var pass_shot := false
	for frame in 6000:
		var other = game.traffic.vehicles.front()
		var gap: float = other.distance-m.distance
		if gap<90.0:
			lane = -other.lane
		aim = move_toward(aim,lane*offset,1.9*DT)
		var target := m.path.centre(m.distance+m.speed*0.48)+aim
		var error := target-m.x-m.lateral*0.48-m.steer*0.55
		var turn := int(error>0.20)-int(error< -0.20)
		if turn!=steering:
			if steering!=0:
				contact(2,"right" if steering>0 else "left",false)
			if turn!=0:
				contact(2,"right" if turn>0 else "left",true)
			steering = turn
		if m.speed<27.0 and not gas or m.speed>29.0 and gas:
			gas = not gas
			contact(1,"gas",gas)
		var was_passed: bool = other.passed
		game._physics_process(DT)
		if game.stopped or m.at_edge or game.ledger.hits!=0:
			check(false,"%s interrupted at %.1f m" % [label,m.distance])
			return
		if not was_passed and other.passed:
			passed += 1
		if not bend_shot and m.distance>=155:
			await capture(label+"-bend")
			bend_shot = true
		if not pass_shot and gap<12:
			await capture(label+"-pass")
			pass_shot = true
		if game.road.origin!=sector:
			sector = game.road.origin
			var slot = game.road.slots[posmod(sector,game.road.slots.size())]
			check(get_node_count()==nodes and slot.index==sector,label+" sector recycling")
			check(slot.ground.get_shader_parameter("bend")==Profile.coefficients(sector,0,m.path.route),label+" asphalt bend")
			check(slot.ground.get_shader_parameter("rise")==Profile.coefficients(sector,1,m.path.route),label+" asphalt rise")
		if m.distance>=TARGET:
			break
	print("%s %.1f m, %d overtakes, %d hits" % [label,m.distance,passed,game.ledger.hits])
	check(m.distance>=TARGET and passed>=2,label+" long drive through traffic")


func run() -> void:
	check_routes()
	var directory := ProjectSettings.globalize_path("res://../build/routes/")
	DirAccess.make_dir_recursive_absolute(directory)
	var prefix := directory+"wallet-%d-" % OS.get_process_id()
	game = load("res://drive.tscn").instantiate()
	game.profile_path = prefix
	root.add_child(game)
	game.set_physics_process(false)
	for frame in 8:
		await process_frame
	check(game.shop.route==Profile.ALPINE,"original route by default")
	for i in [1,2,0]:
		var event := InputEventKey.new()
		event.keycode = [KEY_1,KEY_2,KEY_3][i]
		event.pressed = true
		root.push_input(event,true)
		event.pressed = false
		root.push_input(event,true)
		check(game.shop.route==i and game.in_garage,"keyboard selection")
	await capture("garage")
	var bank := 0
	var runs := 0
	for route in [Profile.WINTER,Profile.JAPAN,Profile.ALPINE]:
		if failed:
			break
		var label: String = ["alpine","winter","japan"][route]
		await tap("drive")
		check(game.in_garage and game.shop.page=="routes","route confirmation required")
		await tap("route/"+str(route))
		check(game.in_garage and game.shop.route==route,label+" selection")
		await tap("launch")
		var path: Profile = game.motion.path
		check(not game.stopped and game.road.route==route and path.route==route and game.traffic.path.route==route,label+" shared route")
		check(game.ledger.balance==bank and game.ledger.runs==runs,label+" progress on switch")
		var restored := Ledger.new()
		restored.open(prefix)
		check(restored.route==route and restored.balance==bank and restored.runs==runs,label+" saved selection and earnings")
		check(is_equal_approx(path.width,3.45 if route==Profile.JAPAN else 5.25),label+" road width")
		var first = game.traffic.vehicles.front()
		check(first.lane==(-1 if route==Profile.JAPAN else 1) and first.lane*game.motion.x>0,label+" starting lane")
		check(is_equal_approx(first.position.x,path.centre(first.distance)+path.lane*first.lane),label+" traffic placement")
		if route==Profile.ALPINE or failed:
			break
		await capture(label+"-start")
		await tap("pause")
		var time: float = game.road.weather_time
		game._physics_process(DT)
		check(game.stopped and game.road.weather_time==time,label+" pause freezes weather")
		await tap("continue")
		await drive(label)
		if failed:
			break
		bank += game.ledger.earned
		runs += 1
		await tap("end")
		check(game.stopped and game.ledger.runs==runs and game.ledger.balance==bank,label+" bank run")
		await tap("continue")
		check(game.road.route==route and game.motion.distance==0 and game.ledger.balance==bank,label+" restart")
		await tap("end")
		await tap("finish")
		check(game.in_garage and game.shop.route==route,label+" return to garage")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.30).timeout
	for i in 2:
		if FileAccess.file_exists(prefix+str(i)+".cfg"):
			DirAccess.remove_absolute(prefix+str(i)+".cfg")
	if not failed:
		print("ROUTES_TEST_OK")
	quit(1 if failed else 0)
