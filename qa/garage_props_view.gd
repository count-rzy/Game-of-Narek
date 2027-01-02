extends SceneTree
## Same genuine fixture and in-game camera before/after. Two additional cameras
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
		for i in 3: await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		check(im.get_size()==resolution and im.save_png(out+name+".png")==OK,"capture "+name)
	print("GARAGE_PROPS_FRAME ",name," ",root.size)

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
	for child in room.find_children("*","MeshInstance3D",true,false):
		var m: MeshInstance3D = child
		if m.mesh==null: continue
		var in_import: bool = imported.is_ancestor_of(m)
		batches += m.mesh.get_surface_count()
		for j in m.mesh.get_surface_count():
			var a = m.mesh.surface_get_arrays(j)
			var count: int = a[Mesh.ARRAY_INDEX].size()/3 if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size()/3
			triangles += count
			if in_import: imported_triangles += count
		if in_import and m.material_override is StandardMaterial3D:
			var mat := m.material_override as StandardMaterial3D
			if mat.normal_enabled and mat.normal_texture!=null and mat.albedo_texture!=null:
				tread_count += 1
	check(batches<=23 and triangles<60000,"mobile static surface/geometry budget")
	check(imported_triangles>12000,"replacement is actual detailed geometry")
	check(tread_count==1,"real KX81 casing normal map bound")
	print("GARAGE_PROPS_BUDGET ",batches," surfaces ",triangles," triangles; Blender ",imported_triangles,"; tyre normal batches ",tread_count)

func run() -> void:
	out = ProjectSettings.globalize_path("res://../build/garage-props/")
	if rendering: check(DirAccess.make_dir_recursive_absolute(out)==OK,"folder")
	else: root.size = WIDE
	game = load("res://drive.tscn").instantiate()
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
	root.size = WIDE
	await settle()
	game.shop.hide()
	await inspect(Vector3(-4.72,1.54,-0.38),Vector3(-4.72,1.44,-4.42),38.0,"tool-detail")
	await inspect(Vector3(5.56,1.57,-0.37),Vector3(5.56,1.46,-4.27),39.0,"rack-detail")
	await inspect(Vector3(-3.73,1.35,0.1),Vector3(-3.72,1.42,-3.55),42.0,"lift-detail")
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
