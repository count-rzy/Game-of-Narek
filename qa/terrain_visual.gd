extends SceneTree
## Deterministic, unedited A/B images of the actual game's normal driving camera.
## Position selection is QA-only; scenic_test.gd independently drives the routes.
const Profile = preload("res://world/profile.gd")
var game
var failed := false
var out := ""
var recording := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed=true
		printerr("TERRAIN_VISUAL_FAIL ",label)

func metrics(track: int) -> void:
	var data: Array = game.road.skyline.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var layers := {}
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var ymax := -1000.0
	for i in vertices.size():
		check(vertices[i].is_finite() and normals[i].is_finite(),"finite vertex normal")
		ymax=maxf(ymax,vertices[i].y)
		layers[roundi(colors[i].r*1000)]=true
	var max_template := 0
	for t: Array in game.road.templates:
		var count := 0
		for mesh: ArrayMesh in t:
			count += mesh.surface_get_array_len(0)
		max_template=maxi(max_template,count)
	check(game.road.skyline.mesh.get_surface_count()==1,"one skyline material surface")
	check(max_template<350000,"cached sector budget")
	if track==Profile.ALPINE and OS.get_cmdline_user_args().has("--candidate"):
		check(vertices.size()==137*91 and indices.size()/3==2*136*90,"bounded contiguous DEM geometry")
		check(layers.size()==1 and ymax>150.0,"single substantial real landscape; no duplicated ridge layers")
		check(data[Mesh.ARRAY_TANGENT].size()==4*vertices.size(),"baked normal tangents")
		var material = game.road.skyline.material_override
		check(material is ShaderMaterial and material.get_shader_parameter("terrain_normal")!=null and material.get_shader_parameter("terrain_roughness")!=null and material.get_shader_parameter("rock_detail")!=null,"physical material with real residual normals and triplanar rock")
		for i in range(0,vertices.size(),53):
			var p: Vector3=vertices[i]
			if absf(p.x)<80.0 and -p.z<560.0: check(p.y<0.0,"clear road corridor")
	print("TERRAIN_BUDGET route=",track," skyline_vertices=",vertices.size()," skyline_triangles=",indices.size()/3," groups=",layers.size()," height=",ymax," max_sector_vertices=",max_template)

func pose(distance: float, wet: bool) -> void:
	var car = game.motion
	car.distance=distance
	car.x=car.path.centre(distance)
	car.speed=25.0
	car.gear=3
	var t: float=car.path.locate(distance)
	car.heading=-atan(Profile.slope(car.path.bend,t))
	car.lateral=-sin(car.heading)*car.speed
	if wet:
		for i in 960:
			car.weather.advance(1.0/60.0,distance,car.speed)
		game.road.weather_time=car.weather.clock
	game._update_scene(0.0,true)

func shot(label: String,distance: float,wet := false) -> void:
	pose(distance,wet)
	if recording:
		for f in 8: await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		check(img.get_size()==Vector2i(1280,720),"image resolution")
		var black := 0
		var total := 0
		for y in range(0,720,12):
			for x in range(0,1280,12):
				var px := img.get_pixel(x,y)
				if px.r==0.0 and px.g==0.0 and px.b==0.0: black+=1
				total+=1
		check(black*100<total,"no black pipeline artefacts")
		check(img.save_png(out+label+".png")==OK,"save "+label)
	print("TERRAIN_FRAME ",label," d=",distance)

func run() -> void:
	recording=DisplayServer.get_name()!="headless"
	out=ProjectSettings.globalize_path("res://../build/terrain-visual/")
	if recording:
		check(DirAccess.make_dir_recursive_absolute(out)==OK,"output folder")
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	game.set_physics_process(false)
	game.ledger.restoration=2
	game.ledger.installed.paint="blue"
	for track in 3:
		game.shop.route=track
		game.restart()
		metrics(track)
		if track==Profile.ALPINE:
			await shot("01-alpine-start",12.0)
			await shot("02-alpine-meadow",130.0)
			await shot("03-alpine-bridge",249.0)
			await shot("04-alpine-rock-cut",340.0)
			await shot("05-alpine-bend",895.0)
			await shot("06-alpine-rain",650.0,true)
		elif track==Profile.WINTER:
			await shot("07-winter-start",12.0)
			await shot("08-winter-bridge",247.0)
			await shot("09-winter-snow",750.0,true)
		else:
			await shot("10-japan-reference",350.0)
	if not failed: print("TERRAIN_VISUAL_OK")
	else: print("TERRAIN_VISUAL_FAILED")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	quit(1 if failed else 0)

