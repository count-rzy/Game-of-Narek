extends Node
## Only copied into the CI visual APK. Match the actual archived v0.8.0 and
## hotfix capture scene/camera/configuration, then show both revised styles
## and the untouched stock/rust restoration stage. No production save.
var game
var failed := false


func show_frame(label: String) -> void:
	if DisplayServer.get_name()!="headless":
		for i in 3: await RenderingServer.frame_post_draw
	print("NAREK_QA_AERO_"+label)
	if DisplayServer.get_name()!="headless":
		await get_tree().create_timer(8.0).timeout


func check(ok: bool,label: String) -> void:
	if not ok:
		failed=true
		printerr("NAREK_QA_AERO_FAIL ",label)


func run() -> void:
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	add_child(game);game.set_physics_process(false)
	for i in 4: await get_tree().process_frame
	# Match the user's visible v0.8.0 configuration: blue, bronze, track,
	# repaired body and gloss, nine runs, Winter. Factory springs assumed
	# for the A/B since the selected suspension is not shown in their images.
	game.ledger.runs=9;game.ledger.balance=217
	for pair in [["paint","blue"],["rims","bronze"],["aero","track"]]:
		check(game.ledger.buy(pair[0],pair[1]),"purchase "+pair[1])
		check(game.ledger.install(pair[0],pair[1]),"install "+pair[1])
	check(game.ledger.restore(1),"restore");check(game.ledger.restore(2),"polish")
	check(game.ledger.balance==91,"fixture wallet")
	game.shop.route=1
	game.enter_garage()
	var revised: ArrayMesh=game.car.aero.mesh
	check(revised!=null,"revised paid kit")
	for pair in [["AFTER_REAR",0.0],["AFTER_QUARTER",0.61],["AFTER_SIDE",PI*0.5],["AFTER_FRONT",2.42]]:
		game.car.rotation.y=pair[1];await show_frame(pair[0])
	game.restart()
	await show_frame("AFTER_ROAD")
	game.finish_drive();game.enter_garage()
	check(game.ledger.buy("aero","street"),"buy street")
	check(game.ledger.install("aero","street"),"install street")
	game.enter_garage();game.car.rotation.y=0.61
	await show_frame("STREET")
	check(game.ledger.install("aero","stock"),"install factory")
	game.enter_garage();game.car.rotation.y=0.61
	await show_frame("STOCK")
	check(game.ledger.install("aero","track"),"refit track")
	game.ledger.balance=300
	check(game.ledger.buy("suspension","coil"),"buy coil")
	check(game.ledger.install("suspension","coil"),"install coil")
	game.enter_garage();game.car.rotation.y=0.61
	await show_frame("COIL")
	check(game.car.aero.mesh==revised,"same cached track mesh")
	# A true stock configuration on the same camera, not a hidden kit
	# or a paint-only variant. Restore values apply only to this QA save.
	check(game.ledger.install("aero","stock"),"refit factory")
	check(game.ledger.install("rims","steel"),"factory steel")
	check(game.ledger.install("paint","orange"),"original copper paint")
	check(game.ledger.install("suspension","factory"),"factory springs")
	game.ledger.restoration=0
	game.enter_garage()
	check(game.car.aero.mesh==null,"no aero stock")
	for pair in [["RUST_REAR",0.61],["RUST_SIDE",PI*0.5],["RUST_FRONT",2.42]]:
		game.car.rotation.y=pair[1];await show_frame(pair[0])
	game.sound.shutdown();game.queue_free()
	await get_tree().process_frame;await get_tree().create_timer(0.35).timeout
	if not failed: print("NAREK_QA_AERO_OK")
