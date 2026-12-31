extends SceneTree
const Profile = preload("res://world/profile.gd")
var game
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL CRASH ",label)
		failed=true

func tick(frames: int) -> void:
	for i in frames:
		game._physics_process(1.0/60.0)

func run() -> void:
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.sound.set_backgrounded(false)
	game.ledger.balance=40
	game.ledger.restoration=2
	game.restart()
	var before: int=game.ledger.balance
	game.ledger.advance(3.0,50.0,25.0)
	# Actual rear-end collision from a known traffic placement and closing speed.
	game.motion.distance=120.0
	game.motion.x=game.motion.path.centre(120.0)+2.45
	game.motion.speed=36.0
	game.traffic.vehicles.front().place(125.0,1)
	game._update_scene(0,true)
	tick(6)
	check(game.crash_active and game.stopped and game.ledger.result=="Авария","rear impact starts visual sequence")
	check(game.ledger.balance==before and game.ledger.hits==1 and game.ledger.lost>0,"forfeit once at impact")
	var original: Vector3=game.car.position
	var original_camera: Vector3=game.camera.position
	var original_yaw: float=game.car.rotation.y
	var d: float=game.motion.distance
	var cash: int=game.ledger.balance
	var particle_nodes: int=get_node_count()
	check(game.hud.crash_progress>=0 and game.crash_fx.visible,"crash HUD and particles")
	game.pause_drive()
	game.restart()
	game.enter_garage()
	check(game.crash_active and not game.in_garage,"cannot skip via pause, restart or garage during animation")
	tick(28)
	check(game.car.position.distance_to(original)>0.14 and absf(game.car.rotation.y-original_yaw)>0.07,"visible slide and yaw")
	check(game.camera.position.distance_to(original_camera)>0.14,"camera follows crash")
	check(game.motion.distance==d and game.ledger.balance==cash and game.ledger.hits==1,"no physics/payout after crash")
	tick(120)
	check(not game.crash_active and game.hud.crash_progress<0 and game.hud.paused and not game.crash_fx.visible,"results after animation")
	check(get_node_count()==particle_nodes,"fixed particle pool")
	check(game.hud.modulate.a>0.99,"results fade completed")
	game.repair()
	check(game.ledger.condition==100 and game.ledger.balance==cash-10,"repair after sequence")
	var repaired_cash: int=game.ledger.balance
	# Actual side collision against the guardrail.
	game.restart()
	game.motion.speed=33.0
	game.motion.x=Profile.EDGE-1.035
	game.motion.lateral=18.0
	game.motion.heading=-0.62
	game.motion.steer=1.0
	game._update_scene(0,true)
	tick(4)
	check(game.crash_active and game.crash_wall and game.ledger.condition==0,"wall collision animation")
	var side: float=game.car.position.x
	tick(30)
	check(game.car.position.x<side-0.15,"wall impact rebounds inside road")
	tick(120)
	check(not game.crash_active and game.ledger.balance==repaired_cash and game.ledger.hits==1,"wall result no duplicate loss")
	game.enter_garage()
	check(game.in_garage and game.hud.crash_progress<0 and game.hud.modulate.a==1.0,"garage reset")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.30).timeout
	if not failed:
		print("CRASH_TEST_OK")
	quit(1 if failed else 0)
