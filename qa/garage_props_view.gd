extends SceneTree
## Same genuine fixture and in-game camera before/after. The additional cameras
## are QA-only close inspection of the actual imported meshes, never mockups.
const WIDE := Vector2i(2048,921)
const SMALL := Vector2i(960,540)
const Catalog = preload("res://garage/catalog.gd")
var baseline := "--baseline" in OS.get_cmdline_user_args()
var rendering := DisplayServer.get_name()!="headless"
var game
var failed := false
var out := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, name: String) -> void:
	if not ok:
		failed = true
		printerr("GARAGE_PROPS_FAIL ",name)

func settle() -> void:
	for i in 2: await process_frame

func tap(key: String) -> void:
	await settle()
	var ui = game.shop if game.in_garage else game.hud
	check(ui.buttons.has(key),"button "+key)
	if not ui.buttons.has(key): return
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = ui.buttons[key].get_center()
		root.push_input(e,true)
	await settle()

func still(name: String, resolution: Vector2i) -> void:
	check(root.size==resolution,"size "+name)
	if rendering:
		root.disable_3d = false
		for i in 2: await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		check(im.get_size()==resolution and im.save_png(out+name+".png")==OK,"capture "+name)
	if rendering: root.disable_3d = true
	print("GARAGE_PROPS_FRAME ",name," ",root.size)

func motion() -> void:
	# Exercise the same yaw/elevation signal as a continuous touch drag.
	var path := out+"frames/"
	check(DirAccess.make_dir_recursive_absolute(path)==OK,"clip folder")
	root.disable_3d = false
	for i in 72:
		var t := smoothstep(0.0,1.0,i/71.0)
		game.shop.rotated.emit(-0.60+PI*t-game.studio.angle,0.45*sin(PI*t)-game.studio.lift)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size()==SMALL and image.save_jpg(path+"%03d.jpg" % i,0.97)==OK,"clip frame")
	root.disable_3d = true
	game.shop.rotated.emit(-PI,0.0)


func inspect(pos: Vector3, look: Vector3, fov: float, label: String) -> void:
	var camera: Camera3D = game.studio.camera
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	camera.position = pos
	camera.look_at(look)
	camera.fov = fov
	await still(label,WIDE)

func geometry() -> void:
	var room: Node3D = game.studio.get_node("RealisticWorkshop")
	var imported: Node3D = room.get_node_or_null("BlenderServiceEquipment")
	check(imported!=null,"original Blender props instantiated")
	if imported==null: return
	var batches := 0
	var triangles := 0
	var imported_triangles := 0
	var tread_count := 0
	var baked_batches := 0
	for child in room.find_children("*","MeshInstance3D",true,false):
		var m: MeshInstance3D = child
		if m.mesh==null: continue
		var in_import: bool = imported.is_ancestor_of(m)
		batches += m.mesh.get_surface_count()
		for j in m.mesh.get_surface_count():
			var a = m.mesh.surface_get_arrays(j)
			var count: int = a[Mesh.ARRAY_INDEX].size()/3 if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size()/3
			triangles += count
			if in_import:
				imported_triangles += count
				if a[Mesh.ARRAY_COLOR]!=null:
					var colours: PackedColorArray = a[Mesh.ARRAY_COLOR]
					for colour in colours:
						if colour.r < 0.96:
							baked_batches += 1
							break
		if in_import and m.material_override is StandardMaterial3D:
			var mat := m.material_override as StandardMaterial3D
			if mat.normal_enabled and mat.normal_texture!=null and mat.albedo_texture!=null:
				tread_count += 1
	check(batches<=23 and triangles<60000,"mobile static surface/geometry budget")
	check(imported_triangles>12000,"replacement is actual detailed geometry")
	check(baked_batches>=10,"imported vertex occlusion")
	check(room.get_node_or_null("NarekPrints")!=null,"original workshop prints")
	var floor_mesh := room.get_node("ConcreteFloor") as MeshInstance3D
	var material := floor_mesh.material_override as ShaderMaterial
	check(material.get_shader_parameter("floor_masks") is Texture2D,"floor data texture")
	var yaw: Vector2 = material.get_shader_parameter("car_yaw")
	check(yaw.is_equal_approx(Vector2(cos(game.car.rotation.y),sin(game.car.rotation.y))),"contact shadow yaw")
	var lights: Array = game.studio.find_children("*","Light3D",true,false)
	var shadow_maps := 0
	for light in lights:
		if light.shadow_enabled: shadow_maps += 1
	check(shadow_maps==1 and lights.size()<=6,"garage light budget")
	print("WORKSHOP_LIGHTING visibility_batches=",baked_batches," lights=",lights.size()," shadow_lights=",shadow_maps)
	check(tread_count==1,"real KX81 casing normal map bound")
	print("GARAGE_PROPS_BUDGET ",batches," surfaces ",triangles," triangles; Blender ",imported_triangles,"; tyre normal batches ",tread_count)

func run() -> void:
	out = ProjectSettings.globalize_path("res://../build/garage-props/")
	if rendering: check(DirAccess.make_dir_recursive_absolute(out)==OK,"folder")
	else: root.size = WIDE
	# Skip 3D drawing during fixture setup only. The UI still processes real touches.
	if rendering: root.disable_3d = true
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.ledger.balance = 401
	game.ledger.runs = 8
	await tap("tab/0")
	await tap("group/restore")
	await tap("commit")
	await tap("item/2")
	await tap("commit")
	await tap("back")
	await tap("back")
	await tap("tab/1")
	await tap("group/paint")
	await tap("item/3")
	await tap("commit")
	await tap("commit")
	await tap("back")
	await tap("group/rims")
	await tap("item/1")
	await tap("commit")
	await tap("commit")
	await tap("back")
	await tap("back")
	check(game.ledger.installed.paint=="red" and game.ledger.installed.rims=="bronze" and game.ledger.restoration==2,"fixture")
	if not baseline: geometry()
	await still("home-wide",WIDE)
	root.size = SMALL
	await settle()
	await still("home-mobile",SMALL)
	if rendering and "--motion" in OS.get_cmdline_user_args():
		await motion()
	root.size = WIDE
	await settle()
	game.shop.rotated.emit(0.60,0.0)
	await still("rear-wide",WIDE)
	for i in 4: await tap("right")
	await still("front-wide",WIDE)
	game.shop.rotated.emit(-0.60-game.studio.angle,0.0)
	game.shop.hide()
	await inspect(Vector3(-4.72,1.54,-0.38),Vector3(-4.72,1.44,-4.42),38.0,"tool-detail")
	await inspect(Vector3(5.56,1.57,-0.37),Vector3(5.56,1.46,-4.27),39.0,"rack-detail")
	await inspect(Vector3(-3.73,1.35,0.1),Vector3(-3.72,1.42,-3.55),42.0,"lift-detail")
	await inspect(Vector3(-2.65,0.84,3.62),Vector3(-1.72,0.23,1.58),38.0,"floor-detail")
	await inspect(Vector3(-3.23,1.03,0.47),Vector3(-3.1,0.46,-2.58),41.0,"jack-detail")
	game.shop.show()
	game.studio.frame(game.shop.size,game.shop.center,game.shop.available)
	await tap("drive")
	await tap("launch")
	check(not game.in_garage,"launch")
	await tap("end")
	await tap("finish")
	check(game.in_garage and game.ledger.installed.rims=="bronze","return and retained equipment")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.35).timeout
	if not failed: print("GARAGE_PROPS_OK")
	quit(1 if failed else 0)
