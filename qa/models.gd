extends SceneTree
## Inspection rig only. Gameplay keeps its single rear camera.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var game = load("res://drive.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	for i in 10:
		await process_frame
	game.restart()
	var van = game.traffic.vehicles[0]
	var wagon = game.traffic.vehicles[1]
	game.camera.fov = 41
	var versions := OS.get_cmdline_user_args()
	var folder := "early" if versions.has("early") else "new"
	var dir := ProjectSettings.globalize_path("res://../build/models-"+folder+"/")
	DirAccess.make_dir_recursive_absolute(dir)
	for shot in ["coupe","tail","nose","van","wagon","road"]:
		van.visible = shot=="van" or shot=="road"
		wagon.visible = shot=="wagon" or shot=="road"
		game.car.visible = shot not in ["van","wagon"]
		van.position = game.car.position
		wagon.position = game.car.position
		van.rotation = Vector3.ZERO
		wagon.rotation = Vector3.ZERO
		var height := 0.76
		var offset := Vector3(4.5,2.1,5.32)
		if shot=="tail":
			offset = Vector3(0.1,1.23,5.6)
		if shot=="nose":
			offset = Vector3(4.2,1.84,-5.25)
		if shot=="van":
			height = 1.0
		game.camera.position = game.car.position+offset
		game.camera.look_at(game.car.position+Vector3.UP*height)
		if shot=="road":
			van.position = Vector3(-2.4,0,-6.2)
			wagon.position = Vector3(2.4,0,-12)
			game.car.position = Vector3(0.1,0,0)
			game.camera.position = Vector3(0.1,2.06,6.9)
			game.camera.rotation = Vector3(-0.105,0,0)
			game.camera.fov = 53
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image().save_png(dir+shot+".png")
		if result!=OK:
			quit(1)
			return
	quit()
