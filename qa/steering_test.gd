extends SceneTree
## Exercise the main scene using screen pixels and the real window stretch.
## godot --headless --path project --script ../qa/steering_test.gd
var game
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL STEERING ",root.size," ",label)
		failed = true


func touch(index: int, p: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = (root.get_final_transform()*p).round()
	event.pressed = down
	event.canceled = canceled
	root.push_input(event,false)


func tap(p: Vector2) -> void:
	touch(0,p,true)
	touch(0,p,false)


func key(logical: Key, physical: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = logical
	event.physical_keycode = physical
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tick(count: int) -> void:
	for frame in count:
		game._physics_process(1.0/60.0)
		game.hud._animate_instruments(1.0/60.0)


func exercise(screen: Vector2i) -> void:
	root.size = screen
	for frame in 5: await process_frame
	var shop = game.shop
	check(game.in_garage and root.size==screen,"window and initial garage")
	var start: float = game.studio.angle
	for side in ["left","right"]:
		var button: Rect2 = shop.buttons[side]
		check(button.size==Vector2(74,60) and not button.grow(10).intersects(shop.buttons.zoom),"garage spacing")
		tap(button.position+Vector2(3,3))
		check(is_equal_approx(game.studio.angle,start-PI/4 if side=="left" else start),"garage rotation "+side)
	tap(shop.buttons.drive.get_center())
	for frame in 2: await process_frame
	check(game.in_garage and shop.buttons.has("launch"),"route confirmation required")
	tap(shop.buttons.launch.get_center())
	var hud = game.hud
	check(not game.in_garage and not game.stopped,"start via drive button")
	check(hud.size==Vector2(1280 if screen.x==960 else 1601,720),"expanded viewport")
	check(hud.STEER_FACE==Vector2(122,112),"visible steering plate size")
	var dial := Rect2(hud.dial_center-Vector2(132,85)*hud.dial_scale,Vector2(264,135)*hud.dial_scale)
	for side in ["left","right"]:
		var hit: Rect2 = hud.buttons[side].grow(hud.TOUCH_PAD)
		check(hit.size==Vector2(168,160) and hud.safe.encloses(hit),"actual touch size "+side)
		check(not dial.intersects(hit),"dial clearance "+side)
		for other in ["gas","brake","pause","end"]:
			check(not hit.intersects(hud.buttons[other].grow(hud.TOUCH_PAD)),"separate from "+other)
		for point in [hit.position+Vector2(2,2),hit.end-Vector2(2,2)]:
			touch(1,point,true)
			check(hud.fingers.get(1)==side,"outer edge "+side)
			touch(1,point,false)
	var gas: Vector2 = hud.buttons.gas.get_center()
	var brake: Vector2 = hud.buttons.brake.get_center()
	touch(2,gas,true)
	tick(120)
	var start_x: float = game.motion.x
	# Both points are beyond the old rectangles. The space between them stays neutral.
	touch(1,Vector2(182,552),true)
	tick(17)
	check(game.motion.x<start_x-0.1 and hud.press.left>0.99 and game.motion.throttle>0.99,"left and gas")
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = (root.get_final_transform()*Vector2(202,552)).round()
	root.push_input(drag,false)
	check(hud.controls()==Vector3(0,1,0),"drag across gap keeps gas")
	drag.position = (root.get_final_transform()*Vector2(358,552)).round()
	root.push_input(drag,false)
	tick(34)
	check(game.motion.steer>0.9 and game.motion.lateral>0.3 and hud.press.right>0.99,"right and gas")
	touch(2,gas,false)
	touch(3,brake,true)
	tick(5)
	check(game.motion.braking and hud.controls()==Vector3(1,0,1),"brake while steering")
	touch(1,Vector2(358,552),false,true)
	check(hud.controls()==Vector3(0,0,1),"cancel one finger")
	touch(3,brake,false)
	# Different logical keycodes ensure WASD follow physical key positions.
	key(KEY_Q,KEY_A,true)
	key(KEY_Z,KEY_W,true)
	check(hud.controls()==Vector3(-1,1,0),"physical A and W")
	key(KEY_Q,KEY_A,false)
	key(KEY_Z,KEY_W,false)
	key(KEY_E,KEY_D,true)
	key(KEY_X,KEY_S,true)
	check(hud.controls()==Vector3(1,0,1),"physical D and S")
	key(KEY_E,KEY_D,false)
	key(KEY_X,KEY_S,false)
	for code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_SPACE]:
		key(code,code,true)
		var expected := Vector3(int(code==KEY_RIGHT)-int(code==KEY_LEFT),int(code==KEY_UP),int(code in [KEY_DOWN,KEY_SPACE]))
		check(hud.controls()==expected,"keyboard "+OS.get_keycode_string(code))
		key(code,code,false)
	check(hud.controls()==Vector3.ZERO and hud.fingers.is_empty(),"all released")
	print("STEERING ",screen," viewport ",hud.size," target pixels ",root.get_final_transform()*hud.buttons.left)
	tap(hud.buttons.end.get_center())
	tap(hud.buttons.finish.get_center())
	check(game.in_garage,"return to garage")


func run() -> void:
	game = load("res://drive.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	await exercise(Vector2i(960,540))
	await exercise(Vector2i(2048,921))
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	if not failed: print("STEERING_TEST_OK")
	quit(1 if failed else 0)
