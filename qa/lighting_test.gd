extends SceneTree
## Visual regression on a real renderer. No player data, no post-editing.
const Profile = preload("res://world/profile.gd")
var game
var failed := false
var folder := ProjectSettings.globalize_path("res://../build/lighting/")
var view := SubViewport.new()


func _initialize() -> void:
	run.call_deferred()


func shot(label: String) -> Image:
	for frame in 3:
		await RenderingServer.frame_post_draw
	var result := view.get_texture().get_image()
	if result.get_size()!=Vector2i(1920,1080) or result.save_png(folder+label+".png")!=OK:
		printerr("Unable to write ",label)
		failed = true
	return result


func compare_reflections(track: String) -> void:
	var on := await shot(track)
	for slot in game.road.slots:
		slot.ground.next_pass = null
	var off := await shot(track+"-without-ssr")
	for slot in game.road.slots:
		slot.ground.next_pass = slot.reflections
	# Sample the lower half, keeping the camera, light, weather and car fixed.
	var pixels := 0
	var changed := 0
	for y in range(on.get_height()/2,on.get_height(),3):
		for x in range(0,on.get_width(),3):
			var delta := on.get_pixel(x,y)-off.get_pixel(x,y)
			pixels += 1
			if maxf(maxf(absf(delta.r),absf(delta.g)),absf(delta.b))>0.025:
				changed += 1
	var fraction := float(changed)/pixels
	print(track," SSR visible on %.2f%% of lower frame samples" % (100.0*fraction))
	if fraction<0.005:
		printerr("Missing visible road reflections on ",track)
		failed = true


func run() -> void:
	if not RenderingServer.get_rendering_device():
		printerr("Run with a graphics device and the Mobile renderer.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	# A desktop window may be clamped to the monitor's usable area.
	view.size = Vector2i(1920,1080)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = root.msaa_3d
	view.own_world_3d = true
	root.add_child(view)
	game = load("res://drive.tscn").instantiate()
	game.profile_path = ""
	view.add_child(game)
	game.set_physics_process(false)
	for frame in 6:
		await process_frame
	var aa := view.screen_space_aa
	for route in [Profile.WINTER,Profile.JAPAN]:
		var label := "winter" if route==Profile.WINTER else "japan"
		game.shop.route = route
		game.restart()
		game.hud.hide()
		await compare_reflections(label)
		# Exercise camera movement and the first sector rebase with real draw calls.
		game.hud.fingers[0] = "gas"
		var lane: float = game.motion.x
		for i in 29:
			for tick in 20:
				var m = game.motion
				var target: float = m.path.centre(m.distance+m.speed*0.48)+lane
				var error: float = target-m.x-m.lateral*0.48-m.steer*0.55
				game.hud.fingers.erase(1)
				if absf(error)>0.20:
					game.hud.fingers[1] = "right" if error>0 else "left"
				game._physics_process(1.0/60.0)
			await RenderingServer.frame_post_draw
		print(label," rendered through ",game.motion.distance," m")
		if game.motion.distance<100.0 or game.stopped:
			failed = true
		await shot(label+"-drive")
		game.finish_drive()
		game.enter_garage()
		if view.screen_space_aa!=aa or game.car.glass.get_shader_parameter("route")!=Profile.ALPINE:
			printerr("Garage visuals did not reset")
			failed = true
	game.sound.shutdown()
	view.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	if not failed:
		print("LIGHTING_TEST_OK")
	quit(1 if failed else 0)
