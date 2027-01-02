extends SceneTree
## Captures real workshop, not a concept image; baseline and candidate use
## identical isolated profile state, controls, camera and display sizes.
const WIDE := Vector2i(2048,921)
const SMALL := Vector2i(960,540)
const OUT := "res://../build/garage-frames/"
var rendering := DisplayServer.get_name() != "headless"
var baseline := "--baseline" in OS.get_cmdline_user_args()
var game
var failed := false
var folder := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("GARAGE_REALISM_FAIL ",message)

func touch(pos: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = (root.get_final_transform()*pos).round()
	event.pressed = down
	root.push_input(event,false)

func tap(key: String) -> void:
	for i in 2: await process_frame
	var ui = game.shop if game.in_garage else game.hud
	if not ui.buttons.has(key):
		check(false,"missing button "+key)
		return
	var p: Vector2 = ui.buttons[key].get_center()
	touch(p,true)
	touch(p,false)

func still(name: String, dimensions: Vector2i) -> void:
	check(root.size == dimensions,"size "+name)
	if rendering:
		for frame in 3: await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		check(im.get_size()==dimensions,"PNG size "+name)
		check(im.save_png(folder+name+".png")==OK,"PNG "+name)
	print("GARAGE_FRAME ",name," ",root.size)

func mesh_budget() -> void:
	var workshop := game.studio.get_node_or_null("RealisticWorkshop") as Node3D
	check(workshop!=null,"authored workshop exists")
	if workshop==null: return
	var batches := 0
	var triangles := 0
	for child in workshop.get_children():
		if child is MeshInstance3D:
			batches += 1
			var mesh: Mesh = child.mesh
			check(mesh!=null and mesh.get_surface_count()>0,"populated mesh "+child.name)
			for index in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(index)
				var ids = arrays[Mesh.ARRAY_INDEX]
				var verts = arrays[Mesh.ARRAY_VERTEX]
				triangles += ids.size()/3 if ids!=null and not ids.is_empty() else verts.size()/3
	check(batches<=9,"material batch budget")
	check(triangles>6000 and triangles<60000,"triangle budget")
	print("GARAGE_MESH_BUDGET ",batches," batches ",triangles," triangles")

func run() -> void:
	folder = ProjectSettings.globalize_path(OUT)
	if rendering:
		check(DirAccess.make_dir_recursive_absolute(folder)==OK,"capture dir")
	else: root.size = WIDE
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.hud.set_process(false)
	game.ledger.balance = 326
	game.ledger.runs = 8
	await tap("group/restore")
	await tap("commit")
	await tap("item/2")
	await tap("commit")
	await tap("tab/1")
	await tap("item/3")
	await tap("commit")
	await tap("commit")
	await tap("group/rims")
	await tap("item/1")
	await tap("commit")
	await tap("commit")
	await tap("tab/0")
	check(game.in_garage and game.ledger.restoration==2,"real shop inputs")
	check(game.ledger.installed.paint=="red" and game.ledger.installed.rims=="bronze","real tuning installed")
	if not baseline: mesh_budget()
	await still("front-wide",WIDE)
	await tap("right")
	await tap("right")
	await still("rear-wide",WIDE)
	await tap("zoom")
	await still("zoom-wide",WIDE)
	await tap("zoom")
	root.size = SMALL
	for i in 5: await process_frame
	await still("small",SMALL)
	await tap("drive")
	check(not game.in_garage,"drive from garage")
	await process_frame
	await tap("end")
	await tap("finish")
	check(game.in_garage,"return from drive")
	check(game.ledger.installed.paint=="red" and game.ledger.installed.rims=="bronze","tuning preserved after drive")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.4).timeout
	game = null
	if not failed: print("GARAGE_REALISM_OK")
	quit(1 if failed else 0)
