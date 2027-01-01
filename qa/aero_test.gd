extends SceneTree
## Validate every accessory across the real shop/Drive entrypoint, using only an
## isolated test profile. A mesh's shape is checked independently of a renderer.
const Parts = preload("res://garage/accessories.gd")
const Catalog = preload("res://garage/catalog.gd")
const Body = preload("res://art/fastback.gd")
const Profile = preload("res://world/profile.gd")
const Surface = preload("res://world/road_surface.gd")
const Ledger = preload("res://economy/ledger.gd")
var failed := false
var game
var min_clearance := 100.0
var tested_vertices := 0


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, label: String) -> void:
	if not value:
		failed=true
		printerr("FAIL: ",label)


func geometry(kind: int, mesh: ArrayMesh) -> void:
	check(mesh!=null,"paid kit has geometry")
	if mesh==null: return
	check(mesh.get_surface_count()==1,"single baked surface")
	var a := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array=a[Mesh.ARRAY_INDEX]
	check(verts.size()>700 and verts.size()<4800,"mobile accessory vertex budget")
	check(normals.size()==verts.size(),"normal for every vertex")
	var flank := 0.0
	var min_y := 10.0
	var max_y := 0.0
	var rear := 0.0
	var strakes := 0
	var nose := 0.0
	for i in verts.size():
		var p := verts[i]
		check(p.is_finite() and normals[i].is_finite(),"finite mesh data")
		check(absf(p.x)<0.91,"accessory is inside fender envelope")
		min_y=minf(min_y,p.y);max_y=maxf(max_y,p.y)
		if absf(p.z)<=0.876 and p.y<0.34:
			var actual_sill := absf(Body.side_point(p.z,0.097,1.0).x)
			flank=maxf(flank,absf(p.x)-actual_sill)
			check(absf(p.x)-actual_sill<=0.052,"rocker follows the curved sill")
		if p.y<0.35 and p.z>1.70:
			rear=maxf(rear,p.z)
			check(absf(p.x)<=0.50,"diffuser clear of paired exhausts")
			if p.z>=2.0 and p.z<=2.22 and p.y<0.29: strakes+=1
		nose=minf(nose,p.z)
	for index in indices: check(index>=0 and index<verts.size(),"valid mesh index")
	check(nose>=-2.335 and nose<=-2.29,"splitter follows front bumper outline")
	check(min_y>=0.176,"no plank hanging too low")
	if kind==2:
		check(strakes>20 and rear>2.16 and rear<=2.235,"real recessed diffuser vanes")
		check(max_y>=1.22 and max_y<=1.26,"race airfoil remains visible below roof")
	else:
		check(rear==0.0 and max_y>=0.88 and max_y<1.05,"street ducktail, no track diffuser")
	print("KIT_GEOMETRY ",kind," vertices=",verts.size()," triangles=",indices.size()/3," flank=",flank," floor=",min_y," rear=",rear," nose=",nose," peak=",max_y)


func road_clearance(label: String) -> void:
	var a: MeshInstance3D=game.car.aero
	var verts: PackedVector3Array=a.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	# All relevant lower vertices, every farther duplicate skipped. Compare
	# to the same real triangulated ground as the suspension contacts.
	var origin: float=game.road.origin*Profile.SPAN
	for i in range(0,verts.size(),3):
		var v:=verts[i]
		if v.y>0.35: continue
		var p := a.global_transform*v
		var floor: float=game.motion.suspension.ground_at(origin-p.z,p.x)
		var margin := p.y-floor
		min_clearance=minf(min_clearance,margin)
		tested_vertices+=1
		if margin<0.012:
			check(false,label+" clearance %.4fm" % margin)
			break


func run() -> void:
	geometry(1,Parts.kit(1));geometry(2,Parts.kit(2))
	check(Parts.kit(0)==null,"factory part has no added aero")
	var directory := ProjectSettings.globalize_path("user://aero-test-"+str(OS.get_process_id())+"-")
	game=load("res://drive.tscn").instantiate();game.profile_path=directory
	root.add_child(game);game.set_physics_process(false)
	for i in 4: await process_frame
	var l: Ledger=game.ledger
	l.balance=650;l.runs=9
	for pair in [["paint","blue"],["rims","bronze"],["aero","street"],["aero","track"],["suspension","firm"],["suspension","coil"]]:
		check(l.buy(pair[0],pair[1]),"legitimate purchase "+pair[1])
	check(l.install("paint","blue"),"blue lacquer")
	check(l.install("rims","bronze"),"bronze wheels")
	var balance_after_parts := l.balance
	var ownership := l.owned.duplicate()
	for stage in 3:
		if stage>0: check(l.restore(stage),"real restoration transition")
		for id in ["stock","street","track"]:
			for suspension in ["factory","firm","coil"]:
				if l.installed.aero!=id: check(l.install("aero",id),"owned aero fit")
				if l.installed.suspension!=suspension: check(l.install("suspension",suspension),"owned suspension fit")
				game.enter_garage()
				check((game.car.aero.mesh==null)==(id=="stock"),"correct shop mesh "+id)
				check(game.car.aero.get_parent()==game.car.shell,"accessory follows sprung shell")
				check(game.car.rust.get_shader_parameter("finish_level")==float(stage),"restoration preserved")
				check(game.car.rust.get_shader_parameter("enamel")==Catalog.value(l.installed,"paint"),"paint preserved")
				check(game.car.wheels.size()==4 and game.car.spin==0.0,"wheel setup unchanged")
				if id!="stock":
					check(is_equal_approx(game.car.shell.position.y,game.car.ride_height),"correct garage ride height")
					check(game.car.aero.mesh.get_aabb().position.y+game.car.ride_height>0.12,"ground clearance in garage")
	# Three styles, two paid kits, all routes, hard brake/steer and actual
	# sloping/bridged terrain. Factory body is covered in suspension regression.
	for id in ["street","track"]:
		if l.installed.aero!=id: check(l.install("aero",id),"change kit")
		for suspension in ["factory","firm","coil"]:
			if l.installed.suspension!=suspension: check(l.install("suspension",suspension),"change spring")
			for route in [Profile.ALPINE,Profile.WINTER,Profile.JAPAN]:
				game.shop.route=route;game.restart()
				check(game.car.aero.mesh!=null,"paid kit remains in gameplay")
				var pre_cash:=l.balance
				for d: float in [15.5,116.3,216.0,282.0,561.7,1142.0]:
					game.motion.distance=d
					game.motion.x=Surface.centre_at(route,d)+game.motion.path.lane*0.7
					var t: float=game.motion.path.locate(d)
					game.motion.heading=-atan(Profile.slope(game.motion.path.bend,t))
					game.motion.steer=0
					game._update_scene(0.0,true)
					road_clearance("%s %s route=%d stationary %.1fm" % [id,suspension,route,d])
					for direction: float in [-1.0,1.0]:
						game.motion.steer=direction
						for tick in 45:
							game.motion.suspension.advance(1.0/60.0,d,game.motion.x,game.motion.heading,game.motion.grade,game.motion.wheel_angle(),-12.0,direction*12.0)
						game._update_scene(0.0,false)
						road_clearance("%s %s route=%d loaded %.1fm" % [id,suspension,route,d])
				check(l.balance==pre_cash,"visual QA cannot award money")
				game.finish_drive();game.enter_garage()
	var loaded := Ledger.new();loaded.open(directory)
	check(loaded.owned==ownership and loaded.installed==l.installed and loaded.restoration==2,"equipment, finish and inventory saved")
	check(l.balance==balance_after_parts-84 and loaded.balance==l.balance,"no duplicated charges or sale")
	print("AERO_DYNAMIC_CLEARANCE min=",min_clearance," samples=",tested_vertices)
	for i in 2: DirAccess.remove_absolute(directory+str(i)+".cfg")
	game.sound.shutdown();game.queue_free()
	await process_frame;await create_timer(0.35).timeout
	if not failed: print("AERO_TEST_OK")
	quit(1 if failed else 0)
