extends SceneTree
const WIDE := Vector2i(2048,921)
const SMALL := Vector2i(960,540)
const Catalog = preload("res://garage/catalog.gd")
var game
var failed := false
var rendering := DisplayServer.get_name()!="headless"
var out := ""

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if not value:
		failed = true
		printerr("GARAGE_HUD_FAIL ",label)

func settle() -> void:
	for i in 3: await process_frame

func tap(key: String) -> void:
	await settle()
	var ui = game.shop if game.in_garage else game.hud
	check(ui.buttons.has(key),"button "+key)
	if not ui.buttons.has(key): return
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.pressed = down
		event.position = ui.buttons[key].get_center()
		root.push_input(event,true)
	await settle()

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)
	await settle()

func capture(name: String, resolution: Vector2i) -> void:
	check(root.size==resolution,"screen "+name)
	var buttons: Dictionary = game.shop.buttons
	for name_a in buttons:
		var a: Rect2 = buttons[name_a]
		check(game.shop.safe.encloses(a) and a.size.y>=40,"touch area "+name_a)
		for name_b in buttons:
			if name_a==name_b: continue
			check(not a.intersects(buttons[name_b]),"overlap "+name_a+" "+name_b)
	if rendering:
		for i in 4: await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		check(im.get_size()==resolution and im.save_png(out+name+".png")==OK,"save "+name)
	print("GARAGE_HUD_FRAME ",name," ",root.size)

func run() -> void:
	out = ProjectSettings.globalize_path("res://../build/garage-hud/")
	if rendering:
		check(DirAccess.make_dir_recursive_absolute(out)==OK,"output")
	else: root.size = WIDE
	game = load("res://drive.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.ledger.balance = 401
	game.ledger.runs = 8
	await tap("tab/0")
	await tap("group/restore")
	await tap("commit")
	await tap("item/2")
	await tap("commit")
	await tap("back")
	await tap("back")
	await tap("tab/1")
	await tap("group/paint")
	await tap("item/3")
	await tap("commit")
	await tap("commit")
	await tap("back")
	await tap("group/rims")
	await tap("item/1")
	await tap("commit")
	await tap("commit")
	await tap("back")
	await tap("back")
	check(game.shop.page=="home" and not game.shop.buttons.has("route/0"),"route cards hidden")
	await capture("home-wide",WIDE)
	await tap("tab/2")
	await capture("tech-wide",WIDE)
	await tap("group/engine")
	var before: PackedFloat32Array = game.shop.stats.duplicate()
	var balance: int = game.ledger.balance
	await tap("item/2")
	check(game.shop.stats[1]<before[1] and game.shop.stats[0]==before[0],"turbo improves actual acceleration, not limiter")
	check(game.ledger.balance==balance and game.ledger.installed.engine=="factory","preview free")
	await capture("turbo-wide",WIDE)
	await tap("back")
	check(not game.shop.changed,"back discards preview")
	await tap("group/gearbox")
	await tap("item/2")
	check(game.shop.stats[0]>before[0],"gearbox supplies measured speed limit")
	await tap("back")
	await tap("group/brakes")
	await tap("item/2")
	check(game.shop.stats[2]<before[2],"actual brakes improve stopping distance")
	await tap("back")
	await tap("group/tires")
	await tap("item/2")
	check(game.shop.stats[3]>before[3],"actual tyre grip")
	await tap("back")
	await tap("back")
	await tap("tab/1")
	await tap("group/paint")
	await tap("item/4")
	check(game.shop.changed,"style preview")
	await capture("paint-wide",WIDE)
	await tap("cancel")
	check(not game.shop.changed,"cancel")
	await tap("back")
	await tap("back")
	await tap("drive_row")
	check(game.in_garage and game.shop.page=="routes","route launch is deliberate")
	await tap("route/2")
	await capture("route-wide",WIDE)
	await tap("back")
	check(game.shop.route==2 and game.in_garage,"route selection retained")
	await key(KEY_DOWN)
	check(game.shop.focus_key!="","keyboard focus")
	await key(KEY_ENTER)
	check(game.shop.page=="groups","keyboard activation")
	await key(KEY_ESCAPE)
	check(game.shop.page=="home","keyboard back")
	root.size = SMALL
	await settle()
	await capture("home-mobile",SMALL)
	await tap("tab/2")
	await tap("group/engine")
	await tap("item/2")
	await capture("turbo-mobile",SMALL)
	await tap("drive")
	check(game.in_garage,"preview route picker")
	await tap("route/1")
	await capture("route-mobile",SMALL)
	await tap("launch")
	check(not game.in_garage and game.ledger.route==1 and game.ledger.installed.engine=="factory","explicit launch uses installed parts")
	await tap("end")
	await tap("finish")
	check(game.in_garage and game.shop.route==1 and game.shop.page=="home","back from drive and saved route")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.35).timeout
	if not failed: print("GARAGE_HUD_OK")
	quit(1 if failed else 0)
