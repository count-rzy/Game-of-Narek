extends SceneTree
## Real scene with isolated legacy save data. No access to the player's profile.
const Catalog = preload("res://garage/catalog.gd")
const Ledger = preload("res://economy/ledger.gd")
const Motion = preload("res://driving/motion.gd")
var failed := false
var game
var directory: String
var prefix: String
var root_size := Vector2(1280,720)


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		failed = true
		printerr("FAIL: ",message)


func settle() -> void:
	for j in 3:
		await process_frame


func capture(label: String) -> void:
	if not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(directory+label+".png")==OK,"capture "+label)


func tap(key: String) -> void:
	var ui = game.shop if game.in_garage else game.hud
	if not ui.buttons.has(key):
		printerr("Missing button ",key," ",ui.buttons.keys())
		quit(1)
		await process_frame
		return
	var p = ui.buttons[key].get_center()
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.pressed = down
		e.position = p
		root.push_input(e,true)
	await settle()


func section_menu(n: int) -> void:
	while game.shop.page!="home":
		await tap("back")
	await tap("tab/"+str(n))


func group_menu(key: String) -> void:
	var target := 0 if key in ["repair","restore"] else (1 if key in ["paint","rims","aero","lights"] else 2)
	await section_menu(target)
	await tap("group/"+key)


func launch_route() -> void:
	await tap("drive")
	if game.shop.page!="routes":
		check(false,"route picker must open before launch")
		return
	await tap("launch")


func run() -> void:
	directory = ProjectSettings.globalize_path("res://../build/progression/")
	DirAccess.make_dir_recursive_absolute(directory)
	prefix = directory+"workshop-"+str(OS.get_process_id())+"-"
	var legacy := ConfigFile.new()
	legacy.set_value("wallet","revision",1)
	legacy.set_value("wallet","coins",406)
	legacy.set_value("car","left",13)
	legacy.set_value("car","right",11)
	check(legacy.save(prefix+"1.cfg")==OK,"create isolated v0.3 fixture")
	game = load("res://drive.tscn").instantiate()
	game.profile_path = prefix
	root.add_child(game)
	game.set_physics_process(false)
	await settle()
	var l: Ledger = game.ledger
	check(game.in_garage and l.balance==406 and l.condition==76,"migrate old wallet and damage")
	check(game.shop.route==Motion.Profile.ALPINE,"legacy profile starts on the original pass")
	check(l.owned.is_empty() and l.installed.paint=="orange","old profile gets stock equipment")
	check(not l.install("paint","blue") and not l.restore(2),"deny unowned or out-of-order upgrades")
	check(not l.buy("engine","not-a-part") and not l.buy("paint","orange"),"reject unavailable and stock charges")
	await group_menu("repair")
	await capture("service")
	await tap("commit")
	check(l.balance==403 and l.condition==100 and game.car.wear==Vector2.ZERO,"repair and clear visual damage")
	await group_menu("restore")
	check(not l.restore(1) and not game.shop.buttons.has("commit"),"locked restoration")
	for i in 8:
		l.begin()
		l.bank(500)
		l.bank(500)
		check(l.runs==i+1,"one qualifying finish per run")
		if i==0:
			check(not l.restore(1) and not l.buy("engine","turbo"),"single run cannot finish progression")
	await group_menu("restore")
	await tap("commit")
	check(l.restoration==1 and l.balance==379 and not l.restore(1),"remove oxidation once")
	await tap("item/2")
	await tap("commit")
	check(l.restoration==2 and l.balance==319,"permanent finish")
	await capture("restored")
	await group_menu("paint")
	await tap("item/1")
	check(l.installed.paint=="orange" and l.balance==319 and game.shop.changed,"preview is free")
	await launch_route()
	check(not game.in_garage and l.installed.paint=="orange" and game.car.rust.get_shader_parameter("enamel")==Catalog.value({},"paint"),"discard preview on launch")
	await tap("end")
	await tap("finish")
	check(game.in_garage and game.stopped,"return to garage after results")
	await group_menu("paint")
	await tap("item/1")
	await tap("commit")
	check(l.installed.paint=="orange" and l.balance==316 and not l.buy("paint","blue"),"purchase and installation separate")
	var stash := Ledger.new()
	stash.open(prefix)
	check(stash.owned.has("paint/blue") and stash.installed.paint=="orange","owned without fitting persisted")
	await capture("paint")
	await tap("commit")
	check(l.installed.paint=="blue" and l.balance==316 and not l.install("paint","blue"),"install once for free")
	await tap("item/0")
	await tap("commit")
	check(l.installed.paint=="orange" and l.balance==316,"return to stock")
	await tap("item/1")
	await tap("commit")
	for key in ["rims","aero","lights"]:
		await group_menu(""+key)
		await tap("item/2")
		await tap("commit")
		await tap("commit")
	check(game.car.aero.mesh!=null and l.balance==253,"fit all cosmetic categories")
	await tap("right")
	await tap("left")
	await group_menu("rims")
	await capture("tuned")
	await group_menu("engine")
	await tap("item/2")
	await capture("motor-preview")
	await tap("commit")
	await tap("commit")
	await group_menu("brakes")
	await tap("item/2")
	await tap("commit")
	await tap("commit")
	check(l.balance==7 and l.installed.brakes=="ceramic" and l.installed.engine=="turbo","fit two upgrades")
	await group_menu("tires")
	await tap("item/2")
	check(not l.buy("tires","slick") and not game.shop.buttons.has("commit"),"insufficient funds")
	await tap("cancel")
	await tap("zoom")
	await capture("zoom")
	await tap("zoom")
	await launch_route()
	check(not game.in_garage and game.motion.torque>1.3 and game.motion.brake_gain>1.3,"apply technical setup on launch")
	check(game.car.aero.mesh!=null and game.car.rust.get_shader_parameter("finish_level")==2.0,"keep restored finish and kit on road")
	game.hud.fingers[0] = "gas"
	for j in 221:
		game._physics_process(1.0/60.0)
	check(l.earned>0 and game.motion.distance>35.0,"drive upgraded car")
	await capture("tuned-road")
	game.finish_drive()
	await settle()
	await tap("finish")
	for j in 140:
		game._physics_process(1.0/60.0)
	check(l.balance==7+l.earned and game.stopped,"no duplicate payout")
	var loaded := Ledger.new()
	loaded.open(prefix)
	check(loaded.balance==l.balance and loaded.owned==l.owned and loaded.installed==l.installed and loaded.restoration==2,"reload entire profile")
	print("PROFILE_RELOADED ",loaded.balance," ",loaded.installed)
	for i in 2:
		DirAccess.remove_absolute(prefix+str(i)+".cfg")
	bench()
	if not failed:
		print("GARAGE_TEST_OK")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.30).timeout
	quit(1 if failed else 0)



func sprint(fit: Dictionary) -> float:
	var m := Motion.new()
	m.configure(fit)
	for i in range(1,900):
		m.advance(1.0/60,0,true,false)
		if m.speed*3.6>=100:
			return i/60.0
	return INF


func stop(fit: Dictionary) -> float:
	var m := Motion.new()
	m.configure(fit)
	m.speed = 100/3.6
	for i in 400:
		m.advance(1.0/60,0,false,true)
		if m.speed==0:
			return m.distance
	return INF


func bench() -> void:
	var base := sprint({})
	var tuned := sprint({"engine":"turbo"})
	var clutch := sprint({"clutch":"twin"})
	var standard := stop({})
	var ceramic := stop({"brakes":"ceramic"})
	check(tuned<base and clutch<base and ceramic<standard,"engine, clutch, brakes improve measured performance")
	var stock := Motion.new()
	var firm := Motion.new()
	var grip := Motion.new()
	firm.configure({"suspension":"coil","gearbox":"short"})
	grip.configure({"tires":"slick"})
	for model in [stock,firm,grip]:
		model.speed = 35.0
		for i in 17:
			model.advance(1.0/60,1,false,false)
	check(absf(firm.roll)<absf(stock.roll) and absf(grip.lateral)>absf(stock.lateral),"body roll and lateral grip")
	check(firm.speed_limit<stock.speed_limit and sprint({"gearbox":"short"})<base,"short gear ratios")
	print("0-100 km/h: %.2f -> %.2f s, clutch alone %.2f s; 100-0: %.2f -> %.2f m" % [base,tuned,clutch,standard,ceramic])
