extends SceneTree
## QA only. Use the production scene, workshop, real touch input, and Mobile
## renderer. The only external camera is the low trackside wheel inspection.
const Catalog = preload("res://garage/catalog.gd")
const OUTPUT := "res://../build/wheel-frames/"
const WIDE := Vector2i(2048,921)
const SMALL := Vector2i(960,540)
const DT := 1.0/60.0
var rendering := DisplayServer.get_name()!="headless"
var game
var failed := false
var folder := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("WHEEL_CAPTURE_FAIL ",message)


func touch(index: int, position: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = (root.get_final_transform()*position).round()
	event.pressed = down
	root.push_input(event,false)


func tap(key: String) -> void:
	for i in 2: await process_frame
	var ui = game.shop if game.in_garage else game.hud
	if not ui.buttons.has(key):
		check(false,"unavailable button "+key)
		return
	var p: Vector2 = ui.buttons[key].get_center()
	touch(0,p,true)
	touch(0,p,false)


func still(label: String, size: Vector2i = WIDE) -> void:
	check(root.size==size,"window dimensions "+label)
	if rendering:
		for i in 3: await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size()==size,"image dimensions "+label)
		check(image.save_png(folder+label+".png")==OK,"save "+label)
	print("WHEEL_FRAME ",label," ",root.size," ",game.ledger.installed.rims," ",game.ledger.installed.tires)


func purchase(i: int) -> void:
	await tap("item/"+str(i))
	await tap("commit") # Buy
	await tap("commit") # Install


func tick(frames: int) -> void:
	for i in frames:
		game._physics_process(DT)
		game.hud._animate_instruments(DT)


func show_pair(i: int) -> void:
	var rim: String = Catalog.PARTS.rims[i][0]
	var tire: String = Catalog.PARTS.tires[i][0]
	var label := rim+"-"+tire
	await group_menu("paint")
	await group_menu("rims")
	if i>0: await purchase(i)
	await group_menu("engine")
	await group_menu("tires")
	if i>0: await purchase(i)
	var fit: Dictionary = game.ledger.installed
	check(fit.rims==rim and fit.tires==tire and fit.paint=="red" and game.ledger.restoration==2,"installed "+label)
	# Lower the view with a normal drag, keeping the near tyre above the
	# carousel buttons. Four right taps then reveal the opposite corner.
	touch(0,Vector2(850,420),true)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = (root.get_final_transform()*Vector2(850,288)).round()
	root.push_input(drag,false)
	touch(0,Vector2(850,288),false)
	check(game.studio.lift < -0.7,"garage elevation")
	await still("garage-"+label+"-rear")
	await group_menu("paint")
	await group_menu("rims")
	for j in 4: await tap("right")
	await still("garage-"+label+"-front")

	await launch_route()
	check(not game.in_garage and not game.stopped,"drive")
	touch(1,game.hud.buttons.gas.get_center(),true)
	tick(198)
	var side := "left" if i==0 else "right"
	touch(2,game.hud.buttons[side].get_center(),true)
	tick(10)
	check(game.motion.speed>5.0 and absf(game.motion.steer)>0.15 and game.ledger.hits==0,"moving and steering")
	if i==1:
		await still("hud-2048x921")
		root.size = SMALL
		for frame in 5: await process_frame
		await still("hud-960x540",SMALL)
		root.size = WIDE
		for frame in 5: await process_frame
	game.hud.clear_input()
	game.hud.hide()
	var offset := Vector3(5.4,1.24,-3.5) if i!=1 else Vector3(-5.4,1.24,-3.5)
	var center: Vector3 = game.car.position
	game.camera.position = center+offset.rotated(Vector3.UP,game.car.rotation.y)
	game.camera.look_at(center+Vector3.UP*0.72)
	game.camera.fov = 29.5
	await still("track-"+label)
	game.hud.show()
	await tap("end")
	await tap("finish")
	check(game.in_garage and not game.crash_active,"return to workshop")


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
	folder = ProjectSettings.globalize_path(OUTPUT)
	if rendering:
		check(DirAccess.make_dir_recursive_absolute(folder)==OK,"create capture directory")
	else:
		root.size = WIDE
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.hud.set_process(false)
	# Isolated earned-balance fixture. Use the shop's actual controls and
	# eligibility checks, with no reads or writes to the player's profile.
	game.ledger.balance = 326
	game.ledger.runs = 8
	await group_menu("restore")
	await tap("commit")
	await tap("item/2")
	await tap("commit")
	await group_menu("paint")
	await purchase(3)
	for i in Catalog.PARTS.rims.size():
		await show_pair(i)
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.4).timeout
	if not failed:
		print("WHEEL_CAPTURE_OK" if rendering else "WHEEL_REHEARSAL_OK")
	quit(1 if failed else 0)
