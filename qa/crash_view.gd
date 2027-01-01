extends Node
## Runs only in the separately exported CI visual-check APK, not the release.
var game

func _ready() -> void:
	run.call_deferred()

func tick(frames: int) -> void:
	for i in frames:
		game._physics_process(1.0/60.0)

func show_frame(label: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	print(label)
	# Hold this exact simulation frame for the ADB screenshot, even on slow GPU emulation.
	await get_tree().create_timer(7.0).timeout

func run() -> void:
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	add_child(game)
	game.set_physics_process(false)
	game.ledger.balance=40
	game.ledger.restoration=2
	game.restart()
	game.ledger.advance(3.0,50.0,25.0)
	game.motion.distance=120.0
	game.motion.x=game.motion.path.centre(120.0)+2.45
	game.motion.speed=36.0
	game.traffic.vehicles.front().place(125.0,1)
	game._update_scene(0,true)
	tick(10)
	if not game.crash_active or game.ledger.condition!=0 or game.ledger.balance!=40:
		printerr("NAREK_QA_CRASH_FAIL initial")
		return
	await show_frame("NAREK_QA_CRASH_IMPACT")
	tick(40)
	if not game.crash_active:
		printerr("NAREK_QA_CRASH_FAIL slide")
		return
	await show_frame("NAREK_QA_CRASH_SLIDE")
	tick(125)
	if game.crash_active or not game.hud.paused or game.ledger.balance!=40 or game.ledger.hits!=1:
		printerr("NAREK_QA_CRASH_FAIL result")
		return
	await show_frame("NAREK_QA_CRASH_RESULT")
	game.sound.shutdown()
	game.queue_free()
	await get_tree().process_frame
	await get_tree().create_timer(0.30).timeout
	print("NAREK_QA_CRASH_OK")
	var aero := load("res://qa_aero_view.gd").new() as Node
	add_child(aero)
	await aero.run()
	aero.queue_free()
