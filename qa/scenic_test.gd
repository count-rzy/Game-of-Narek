extends SceneTree
# Test actual entry scene, deterministic spline geometry and bridge streaming.
# Optional -- --capture produces real, unmodified in-game frames. The external
# bridge camera is only a QA view of the same live scene, never used in play.
const Profile = preload("res://world/profile.gd")
const Scenic = preload("res://world/scenic.gd")
const Motion = preload("res://driving/motion.gd")
const DT := 1.0/60.0
var game
var failed := false
var capturing := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		printerr("FAIL SCENIC ",label)
		failed=true

func profile_checks(route: int) -> void:
	var max_slope := 0.0
	var max_grade := 0.0
	var max_curve := 0.0
	var min_x := 0.0
	var max_x := 0.0
	var min_y := 0.0
	var max_y := 0.0
	var uphill := 0
	var downhill := 0
	var variants := {}
	var bridge_count := 0
	for i in range(-1,2000):
		var variant := Scenic.variant_for(i,route)
		variants[variant]=true
		check(variant==Scenic.variant_for(i,route),"deterministic template selection")
		if Scenic.bridge(route,variant): bridge_count+=1
		for channel in 2:
			var p := Profile.coefficients(i,channel,route)
			var q := Profile.coefficients(i+1,channel,route)
			check(absf(Profile.sample(p,1)-Profile.sample(q,0))<0.00008,"position seam")
			check(absf(Profile.slope(p,1)-Profile.slope(q,0))<0.000012,"tangent seam")
			check(absf((2*p.z+6*p.w)-2*q.z)<0.0002,"second derivative seam")
			var extent := Profile.extrema(p,-0.10,1.10)
			for j in 12:
				var t := -0.10+1.20*j/11.0
				var value := Profile.sample(p,t)
				check(value>=extent.x-0.00002 and value<=extent.y+0.00002,"exact cubic culling extent")
				if i<11 or t<0 or t>1: continue
				if channel==0:
					max_slope=maxf(max_slope,absf(Profile.slope(p,t)))
					max_curve=maxf(max_curve,absf(Profile.curvature(p,t)))
					min_x=minf(min_x,value);max_x=maxf(max_x,value)
				else:
					min_y=minf(min_y,value);max_y=maxf(max_y,value)
					var grade := Profile.slope(p,t)
					max_grade=maxf(max_grade,absf(grade))
					if grade>0.025: uphill+=1
					if grade< -0.025: downhill+=1
	print("SCENIC PROFILE route=",route," lateral span=",max_x-min_x," height span=",max_y-min_y," max grade=",max_grade," max tangent=",max_slope," curvature=",max_curve," bridges=",bridge_count)
	check(variants.size()==7,"all seven scenery templates recur")
	check(max_x-min_x>(34.0 if route==Profile.JAPAN else 75.0),"meaningful broad bends")
	check(max_y-min_y>(9.0 if route==Profile.JAPAN else 20.0),"meaningful altitude changes")
	check(uphill>300 and downhill>300,"repeated real climbs and descents")
	check(max_slope<0.32 and max_curve<0.0025 and max_grade<0.095,"bounded sustained grades and curvature")
	if route!=Profile.JAPAN:
		check(Scenic.bridge(route,Scenic.variant_for(2,route)) and bridge_count>70,"repeated actual bridge crossings")
	else:
		check(Scenic.rural(route,Scenic.variant_for(3,route)),"town transitions to countryside")

func contact(index: int, key: String, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index=index;event.position=game.hud.buttons[key].get_center();event.pressed=down
	root.push_input(event,true)

func capture(label: String) -> void:
	if not capturing: return
	if OS.get_cmdline_user_args().has("--focus") and label not in ["03-bridge-driving","04-bridge-structure-QA-camera","06-sweeping-bend","09-turn-overview-QA-camera"]: return
	for i in 2: await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/scenic-visual-final/")
	DirAccess.make_dir_recursive_absolute(folder)
	check(root.get_texture().get_image().save_png(folder+label+".png")==OK,"real capture "+label)
	print("CAPTURED ",label)

func geometry_checks(route: int) -> void:
	var road=game.road
	var max_vertices := 0
	check(road.templates.size()==7 and road.slots.size()==10,"fixed template and sector pool")
	for v in road.templates.size():
		var n := 0
		for mesh: ArrayMesh in road.templates[v]:
			n+=mesh.surface_get_array_len(0)
			check(mesh.get_surface_count()==1,"one surface per existing batch")
		max_vertices=maxi(n,max_vertices)
		if Scenic.bridge(route,v):
			var terrain: Array = road.templates[v][2].surface_get_arrays(0)
			var deco: Array = road.templates[v][1].surface_get_arrays(0)
			var bed := 0
			var water := 0
			var support := 0
			var ribs := 0
			for j in terrain[Mesh.ARRAY_VERTEX].size():
				var p: Vector3=terrain[Mesh.ARRAY_VERTEX][j]
				var tint: Color=terrain[Mesh.ARRAY_COLOR][j]
				if absf(p.x)<3 and p.y< -12: bed+=1
				if tint.a>0.925 and tint.a<0.955:
					water+=1
					check(p.y< -9 and p.y> -12,"water below physical bridge deck")
			for p: Vector3 in deco[Mesh.ARRAY_VERTEX]:
				if absf(p.x)<5.2 and p.y< -8.0: support+=1
				if absf(p.x)>6.2 and p.y>4.0: ribs+=1
			print("SCENIC BRIDGE bed vertices=",bed," water=",water," supports=",support," upper ribs=",ribs)
			check(bed>10 and water>40 and support>40 and ribs>40,"real gorge riverbed, water, piers and through-arch")
			for x: float in [5.6,5.85,6.06,6.37,6.96,7.65,8.6,9.55,16,82]:
				var height := Scenic.winter_bank(x) if route==Profile.WINTER else -0.05
				check(absf(Scenic.valley_ground(x,0,route==Profile.WINTER)-height)<0.00001,"bridge terrain entry seam")
				check(absf(Scenic.valley_ground(x,100,route==Profile.WINTER)-height)<0.00001,"bridge terrain exit seam")
		if Scenic.rural(route,v):
			check(road.templates[v][1].surface_get_array_len(0)<road.templates[0][1].surface_get_array_len(0),"lower density countryside furniture")
	print("SCENIC BUDGET route=",route," max template vertices=",max_vertices)
	check(max_vertices<350000,"bounded cached geometry budget")
	# A real translated vertical/lateral shader mesh remains visible to culling.
	for distance in [250.0,1050.0,2980.0,19900.0]:
		road.follow(distance)
		var slot=road.slots[posmod(Profile.sector(distance),10)]
		check(slot.variant==Scenic.variant_for(slot.index,route),"real streamed variant matches planner")
		var bend := Profile.coefficients(slot.index,0,route)
		var rise := Profile.coefficients(slot.index,1,route)
		for surface: MeshInstance3D in slot.surfaces:
			var data: Array=surface.mesh.surface_get_arrays(0)
			var bounds := surface.custom_aabb.grow(0.005)
			for j in range(0,data[Mesh.ARRAY_VERTEX].size(),157):
				var p: Vector3=data[Mesh.ARRAY_VERTEX][j]
				var t := -p.z/Profile.SPAN
				p+=Vector3(Profile.sample(bend,t),Profile.sample(rise,t),0)
				check(bounds.has_point(p),"deformed vertex enclosed by actual cull bounds")
	road.follow(0.0)

func best_visible_bend() -> float:
	# Pick a location by the actual deviation from the local tangent over the
	# next 140 metres, not simply by absolute road heading.
	var path := Profile.new(Profile.ALPINE)
	var best := 900.0
	var best_score := -1.0
	for d in range(750,1510,5):
		var current := path.centre(d)
		var tangent := Profile.slope(path.bend,path.locate(d))
		var variant := Scenic.variant_for(Profile.sector(d),Profile.ALPINE)
		if Scenic.bridge(Profile.ALPINE,variant): continue
		var score := absf(path.centre(d+140.0)-current-tangent*140.0)
		if variant in [1,4,2,5]: score*=1.22
		if score>best_score:
			best_score=score;best=d
	print("SCENIC visible bend at ",best,"m, 140m lateral deflection score ",best_score)
	return best

func drive(route: int) -> void:
	var m: Motion=game.motion
	var aim := m.x
	var lane := 1 if aim>0 else -1
	var steer := 0
	var gas := false
	var shots := {}
	var targets: Array[Vector2] = []
	if route==Profile.ALPINE:
		targets=[Vector2(130,0),Vector2(192,1),Vector2(249,2),Vector2(340,3),Vector2(best_visible_bend(),4)]
	elif route==Profile.WINTER:
		targets=[Vector2(247,5)]
	else:
		targets=[Vector2(350,6)]
	var names := ["01-alpine-meadow","02-bridge-approach","03-bridge-driving","05-rock-cut","06-sweeping-bend","07-winter-bridge","08-japan-country"]
	var target: float = targets.back().x+47.0
	var nodes := get_node_count()
	var last_origin := 0
	# Normal touch input and the same cautious lane-following rule as the
	# existing 2 km routes test; no teleport or synthetic car state.
	for frame in 5000:
		var other = game.traffic.vehicles.front()
		var gap: float=other.distance-m.distance
		if gap<90.0: lane=-other.lane
		aim=move_toward(aim,lane*m.path.lane*0.90,1.9*DT)
		var error := m.path.centre(m.distance+m.speed*0.48)+aim-m.x-m.lateral*0.48-m.steer*0.55
		var turn := int(error>0.20)-int(error< -0.20)
		if turn!=steer:
			if steer!=0: contact(2,"left" if steer<0 else "right",false)
			if turn!=0: contact(2,"left" if turn<0 else "right",true)
			steer=turn
		if m.speed<27.0 and not gas or m.speed>29.0 and gas:
			gas=not gas;contact(1,"gas",gas)
		game._physics_process(DT)
		if m.at_edge or game.stopped or game.ledger.hits>0:
			check(false,"actual scenic drive interrupted at "+str(m.distance));return
		if game.road.origin!=last_origin:
			last_origin=game.road.origin
			check(get_node_count()==nodes,"unchanged node pool through scenery")
		for shot in targets:
			if m.distance>=shot.x and not shots.has(int(shot.y)):
				shots[int(shot.y)]=true
				await capture(names[int(shot.y)])
				if int(shot.y)==2 and capturing:
					var centre := m.path.centre(m.distance)
					var old_position: Vector3=game.camera.position
					var old_rotation: Vector3=game.camera.rotation
					var old_fov: float=game.camera.fov
					game.camera.fov=68.0
					game.camera.position=Vector3(centre+41.0,m.path.height_at(m.distance)+15.0,game.car.position.z+20.0)
					game.camera.look_at(Vector3(centre,m.path.height_at(m.distance)-3.2,game.car.position.z-4.0))
					await capture("04-bridge-structure-QA-camera")
					game.camera.position=old_position;game.camera.rotation=old_rotation;game.camera.fov=old_fov
				if int(shot.y)==4 and capturing:
					var old_position: Vector3=game.camera.position
					var old_rotation: Vector3=game.camera.rotation
					var old_fov: float=game.camera.fov
					var centre := m.path.centre(m.distance)
					var ahead := m.distance+110.0
					game.camera.fov=62.0
					game.camera.position=Vector3(centre,m.path.height_at(m.distance)+45.0,game.car.position.z+47.0)
					game.camera.look_at(Vector3(m.path.centre(ahead),m.path.height_at(ahead),game.car.position.z-110.0))
					await capture("09-turn-overview-QA-camera")
					game.camera.position=old_position;game.camera.rotation=old_rotation;game.camera.fov=old_fov
		if m.distance>=target: break
	print("SCENIC DRIVE route=",route," distance=",m.distance," hits=",game.ledger.hits)
	check(m.distance>=target and shots.size()==targets.size(),"actual route passes all scenic features")
	contact(1,"gas",false)
	game.finish_drive();game.enter_garage()

func run() -> void:
	capturing=OS.get_cmdline_user_args().has("--capture")
	if capturing and DisplayServer.get_name()=="headless":
		printerr("Capture requires a graphical renderer");quit(1);return
	for route in 3: profile_checks(route)
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	game.set_physics_process(false)
	for i in (5 if capturing else 8): await process_frame
	for route in 3:
		game.shop.route=route
		game.restart()
		geometry_checks(route)
		game._update_scene(0.0,true)
		await drive(route)
		if failed: break
	game.sound.shutdown();game.queue_free();await process_frame
	await create_timer(0.3).timeout
	if not failed: print("SCENIC_TEST_OK")
	quit(1 if failed else 0)
