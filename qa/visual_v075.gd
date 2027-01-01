extends SceneTree
## Authentic renders of the actual game scene, no image manipulation.
var game
var folder := ProjectSettings.globalize_path("res://../build/visual-v075/")
func _initialize() -> void:
	run.call_deferred()
func shot(label: String) -> void:
	for i in 3: await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	result.save_png(folder+label+".png")
	print("CAPTURED ",label)
func run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("Visual capture requires a real display and renderer.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	game.set_physics_process(false)
	for i in 6: await process_frame
	await shot("garage")
	for route in 3:
		game.shop.route=route
		game.restart()
		await shot(["alpine","winter","japan"][route])
		if route==0:
			for label in ["rear","front"]:
				game.camera.fov=40
				game.camera.position=game.car.position+Vector3(4.5,2.1,5.9 if label=="rear" else -5.8)
				game.camera.look_at(game.car.position+Vector3.UP*0.76)
				await shot(label)
	game.sound.shutdown()
	quit()
