extends SceneTree
## Identical A/B poses from the real game. No post-processing of screenshots.
var game
var out := ""
func _initialize() -> void:
	run.call_deferred()
func shot(name: String) -> void:
	for i in 2: await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(out+name+".png")!=OK:
		printerr("CAPTURE FAILED: ",name);quit(1)
	print("CAPTURED ",name)
func run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("A graphical renderer is required");quit(1);return
	out=ProjectSettings.globalize_path("res://../build/quality-"+("before" if OS.get_cmdline_user_args().has("--before") else "after")+"/")
	DirAccess.make_dir_recursive_absolute(out)
	game=load("res://drive.tscn").instantiate();game.profile_path="";root.add_child(game);game.set_physics_process(false)
	for i in 5: await process_frame
	await shot("01-garage")
	game.car.rotation.y=2.20
	await shot("02-garage-front")
	game.restart()
	await shot("03-alpine-rear")
	var centre: Vector3=game.car.position
	var old_pos: Vector3=game.camera.position;var old_rot: Vector3=game.camera.rotation;var old_fov: float=game.camera.fov
	game.camera.fov=40.0;game.camera.position=centre+Vector3(4.6,2.25,5.75);game.camera.look_at(centre+Vector3.UP*0.73)
	await shot("04-alpine-rear-quarter")
	game.camera.position=centre+Vector3(4.6,2.25,-5.75);game.camera.look_at(centre+Vector3.UP*0.73)
	await shot("05-alpine-front-quarter")
	game.camera.position=old_pos;game.camera.rotation=old_rot;game.camera.fov=old_fov
	if not OS.get_cmdline_user_args().has("--before"):
		game.shop.route=2;game.restart();await shot("06-japan")
		game.shop.route=1;game.restart();await shot("07-winter")
	game.sound.shutdown();game.queue_free();await process_frame;await create_timer(0.35).timeout;quit()
