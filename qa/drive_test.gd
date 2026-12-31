extends SceneTree
## Run with --path project --script ../qa/drive_test.gd. Optional -- --capture.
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
	var target := ProjectSettings.globalize_path("res://../build/"+label+".png")
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	check(root.get_texture().get_image().save_png(target)==OK,"capture "+label)


func run() -> void:
	game = load("res://drive.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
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
	touch(2,"right",true)
	tick(120)
	check(game.motion.at_edge and game.motion.x<game.Road.EDGE,"edge limit")
	touch(2,"right",false)
	game.restart()
	touch(0,"gas",true)
	var edge_hits := 0
	for i in 4200:
		# Look a short distance ahead and account for current lateral momentum.
		var desired: float = game.Road.centre(game.motion.distance+game.motion.speed*0.25)+2.4
		var error: float = desired-game.motion.x+sin(game.motion.heading)*game.motion.speed*0.16
		touch(1,"left",error < -0.18)
		touch(2,"right",error > 0.18)
		tick(1)
		if game.motion.at_edge:
			edge_hits += 1
		if i==520:
			await capture("bend")
		if game.finished:
			break
	print("Route: ",game.motion.distance," m in ",game.motion.elapsed," s, edge frames: ",edge_hits)
	check(game.finished and game.stopped and edge_hits==0,"finish route without barrier contact")
	await capture("finish")
	touch(3,"continue",true)
	check(not game.stopped and game.motion.distance==0.0,"replay from finish")
	if not failed:
		print("DRIVE_TEST_OK")
	quit(1 if failed else 0)
