extends SceneTree
## Actual entry scene and input, with optional unmodified renderer screenshots.
## godot --headless --path project --script ../qa/hud_test.gd
## godot --path project --script ../qa/hud_test.gd -- --capture
var game
var failed := false
var capturing := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL HUD: ",label)
		failed=true

func touch(index: int,key: String,down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index=index
	event.position=game.hud.buttons[key].get_center()
	event.pressed=down
	root.push_input(event,true)

func tick(frames: int) -> void:
	for i in frames:
		game._physics_process(1.0/60.0)
		game.hud._animate_instruments(1.0/60.0)

func capture(label: String) -> void:
	if not capturing: return
	for i in 2: await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/hud-visual-final/")
	DirAccess.make_dir_recursive_absolute(folder)
	check(root.get_texture().get_image().save_png(folder+label+".png")==OK,"capture "+label)
	print("CAPTURED ",label)

func run() -> void:
	capturing=OS.get_cmdline_user_args().has("--capture")
	if capturing and DisplayServer.get_name()=="headless":
		printerr("A graphical renderer is required for capture.")
		quit(1)
		return
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	game.set_physics_process(false)
	for frame in (5 if capturing else 12): await process_frame
	check(game.in_garage,"entry scene starts in original garage")
	game.restart()
	var hud=game.hud
	# The release smoke test uses these nominal touch centres; do not shrink them.
	var initial_safe: Rect2=hud.safe
	hud._configure_layout(Rect2(0,0,1280,720))
	check(hud.buttons.left==Rect2(34,540,158,150),"enlarged left target")
	check(hud.buttons.left.has_point(Vector2(95,632)),"legacy left centre still works")
	check(hud.buttons.right==Rect2(212,540,158,150),"enlarged right target")
	check(hud.buttons.right.has_point(Vector2(231,632)),"legacy right centre still works")
	check(hud.buttons.gas==Rect2(1125,536,121,154),"gas target unchanged")
	check(hud.buttons.brake==Rect2(994,574,117,116),"brake target unchanged")
	check(hud.buttons.pause==Rect2(1183,24,63,63),"pause target unchanged")
	check(hud.buttons.end==Rect2(1108,24,63,63),"finish target unchanged")
	check(hud.buttons.finish==Rect2(58,582,354,48),"summary finish target unchanged")
	for safe: Rect2 in [Rect2(45,16,1190,680),Rect2(0,0,1640,720),Rect2(32,48,1216,616)]:
		hud._configure_layout(safe)
		for key: String in hud.buttons:
			check(safe.encloses(hud.buttons[key]),"safe area contains "+key)
		var instrument := Rect2(hud.dial_center-Vector2(132,85)*hud.dial_scale,Vector2(264,135)*hud.dial_scale)
		for key: String in ["left","right","brake","gas"]:
			check(not instrument.intersects(hud.buttons[key]),"dial separated from "+key)
	hud._configure_layout(initial_safe)
	await capture("01-idle")
	touch(1,"gas",true)
	hud._animate_instruments(1.0/60.0)
	check(hud.press.gas>0 and hud.press.gas<1,"progressive press response")
	tick(270)
	check(game.motion.speed>7 and game.motion.gear>=2,"accelerate through actual game")
	check(absf(hud.indicated_revs-game.motion.revs)<0.13,"tachometer tracks actual revolutions")
	check(hud.indicated_gear==game.motion.gear and is_equal_approx(hud.press.gas,1.0),"gear and held gas")
	touch(2,"left",true)
	tick(12)
	check(hud.press.left>=0.99 and hud.controls().x<0,"two simultaneous controls")
	await capture("02-moving-pressed")
	touch(2,"left",false)
	hud._animate_instruments(1.0/60.0)
	check(hud.press.left>0 and hud.press.left<1,"smooth release animation")
	touch(1,"gas",false)
	touch(3,"brake",true)
	tick(12)
	check(game.motion.braking and hud.press.brake>0.99,"brake and visual reaction")
	await capture("03-brake")
	touch(3,"brake",false)
	touch(4,"pause",true)
	check(game.stopped and hud.fingers.is_empty(),"pause clears real contacts")
	for p: float in hud.press.values(): check(p==0.0,"pause clears visual press")
	await capture("04-pause")
	touch(4,"continue",true)
	check(not game.stopped,"continue action")
	touch(4,"end",true)
	check(game.stopped and not game.ledger.result.is_empty(),"manual result action")
	await capture("05-result")
	touch(4,"finish",true)
	check(game.in_garage,"return to original garage")
	for route in [1,2]:
		game.shop.route=route
		game.restart()
		check(hud.indicated_revs==0 and hud.indicated_gear==1,"fresh instrumentation on route restart")
		check(game.motion.path.route==route,"route unchanged")
		touch(1,"gas",true)
		tick(125)
		check(game.motion.speed>0,"route drives")
		await capture("06-winter" if route==1 else "07-japan")
		touch(1,"gas",false)
		game.finish_drive()
		game.enter_garage()
	if not failed: print("HUD_TEST_OK")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	quit(1 if failed else 0)
