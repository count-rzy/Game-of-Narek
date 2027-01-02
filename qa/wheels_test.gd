extends SceneTree
## All imported KX81 wheel combinations, plus real workshop purchase, fitting and launch.
const Drive = preload("res://drive.gd")
const Coupe = preload("res://art/coupe.gd")
const Catalog = preload("res://garage/catalog.gd")
const Suspension = preload("res://driving/suspension.gd")
const Clearance = preload("res://art/kx81_clearance.gd")
var game: Drive
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL WHEELS ",label)
		failed = true

func geometry(car: Coupe) -> void:
	var source := Coupe.WheelModel.instantiate()
	var body := Coupe.Model.instantiate()
	var normals := []
	for slot: String in ["rims","tires"]:
		var options := car.rims if slot=="rims" else car.tyres
		check(options.size()==3 and Catalog.PARTS[slot].size()==3,"full catalogue "+slot)
		var seen := []
		for entry: Array in Catalog.PARTS[slot]:
			var name := ("Rim_" if slot=="rims" else "Tyre_")+str(entry[0])
			var mesh := options[entry[0]] as ArrayMesh
			check(mesh==(source.find_child(name,true,false) as MeshInstance3D).mesh and not seen.has(mesh),"distinct Blender mesh "+name)
			seen.append(mesh)
			check(mesh.get_surface_count()==1,"one draw surface "+name)
			var mat := mesh.surface_get_material(0) as StandardMaterial3D
			var data := mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var unit := true
			for n: Vector3 in data[Mesh.ARRAY_NORMAL]:
				if not n.is_finite() or absf(n.length()-1.0)>0.01:
					unit = false
					break
			check(unit and data[Mesh.ARRAY_NORMAL].size()==vertices.size(),"unit normals "+name)
			var box := mesh.get_aabb()
			if slot=="tires":
				check(absf(box.size.y-2*Suspension.RADIUS)<0.002 and absf(box.size.z-2*Suspension.RADIUS)<0.002 and box.size.x<0.260,"rolling envelope "+name)
				check(data[Mesh.ARRAY_TEX_UV].size()==vertices.size() and data[Mesh.ARRAY_TANGENT].size()==vertices.size()*4,"tangent frame "+name)
				check(mat.normal_enabled and mat.normal_texture!=null and not normals.has(mat.normal_texture),"unique tread normal "+name)
				normals.append(mat.normal_texture)
				var mould := mat.albedo_texture.get_image()
				check(mould.get_format()==Image.FORMAT_L8,"linear single-channel rubber "+name)
				var rubber := mat.albedo_color.srgb_to_linear()*mould.get_pixel(4,100)
				check(rubber.r>=0.007 and rubber.b<0.017 and rubber.r<rubber.b and mat.metallic_specular<=0.35,"dark neutral rubber "+name)
			else:
				check(box.size.x>0.18 and box.end.x<=0.138 and box.size.y>0.5 and box.size.y<0.56,"barrel and bead "+name)
				check(mat.vertex_color_use_as_albedo and mat.metallic>0.5 and mat.roughness<0.6,"metal finish "+name)
				# Compare spoke backs in the caliper sweep against the fixed v5 caliper.
				var margin := 1.0
				var bolt_sectors := {}
				for v in vertices:
					var radius := Vector2(v.y,v.z).length()
					if radius>=0.166 and radius<=0.224:
						margin = minf(margin,v.x-car.wheel_calipers[2].mesh.get_aabb().end.x)
					if radius>0.040 and radius<0.067 and v.x>0.089:
						bolt_sectors[roundi(atan2(v.z,v.y)*5.0/TAU)] = true
				check(margin>0.002 and margin<0.060,"spoke clearance "+name)
				check(bolt_sectors.size()==5,"five raised fasteners "+name)
	var rotor := (source.find_child("Brake_Rotor",true,false) as MeshInstance3D).mesh
	check(rotor.get_aabb().size.y>0.38 and rotor.get_aabb().size.y<0.44,"rotor fits caliper")
	var peak := 0
	var combinations := 0
	for rim: String in car.rims:
		for tyre: String in car.tyres:
			combinations += 1
			car.equip({"rims":rim,"tires":tyre},2,false)
			car.spin = 0.0
			car.pose(0.25,0.4,0,0,false)
			for i in 4:
				var wheel := car.wheels[i]
				var side := signf(wheel.position.x)
				var front := wheel.position.z<0.0
				var inset := Suspension.FRONT_INSET if front else Suspension.REAR_INSET
				var assembly := car.spins[i]
				var caliper := car.wheel_calipers[i]
				check(caliper.mesh==(body.find_child(caliper.name,true,false) as MeshInstance3D).mesh,"retained v5 caliper")
				check(caliper.get_parent()==wheel and caliper.basis.is_equal_approx(Basis.IDENTITY),"caliper stays upright")
				check(assembly.position.is_equal_approx(Vector3(-side*inset,0,0)) and caliper.position.is_equal_approx(assembly.position),"common inset")
				check(is_equal_approx(wheel.rotation.y,-Suspension.visual_steering(0.4) if front else 0.0),"front steering")
				check(is_equal_approx(assembly.rotation.x,-0.25/Suspension.RADIUS),"rolling travel")
				check(car.wheel_rotors[i].mesh==rotor and car.wheel_tyres[i].mesh==car.tyres[tyre] and car.wheel_alloys[i].mesh==car.rims[rim],"independent fitting "+rim+" "+tyre)
				check(assembly.get_child_count()==3,"no overlaid old geometry")
				var count := 0
				for part: MeshInstance3D in [car.wheel_alloys[i],car.wheel_tyres[i],car.wheel_rotors[i],caliper]:
					if part!=caliper:
						var axis := Vector3.RIGHT if part==car.wheel_tyres[i] else Vector3.RIGHT*side
						check(part.get_parent()==assembly and part.basis.x.is_equal_approx(axis) and part.basis.determinant()>0.999,"directed tread and outward rim")
						check(part.get_active_material(0)==part.mesh.surface_get_material(0),"imported finish")
					for surface in part.mesh.get_surface_count():
						count += part.mesh.surface_get_array_len(surface)
				peak = maxi(peak,count)
	check(peak<9500,"vertex budget incl. caliper")
	check(combinations==9,"all rim/tyre combinations")
	print("KX81_WHEELS combinations=",combinations," peak_vertices_with_caliper=",peak," normal_maps=",normals.size())
	source.free()
	body.free()

# The original PBR regression sweeps all rims. Check every replacement tyre
# against the actual body as well, at full lock and under combined loads.
func clearance(car: Coupe) -> void:
	var skin := Clearance.new(car.materials["Body_Paint_Midnight_Titanium"].mesh)
	var worst := -10.0
	var samples := 0
	for tyre: String in car.tyres:
		var vertices: PackedVector3Array = car.tyres[tyre].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for setup: String in ["factory","firm","coil"]:
			var fit := {"tires":tyre,"suspension":setup}
			car.equip(fit,2,false)
			var spring := Suspension.new()
			spring.configure(Catalog.value(fit,"suspension"))
			for turn: float in [-0.4,0.4]:
				for load_vector: Vector2 in [Vector2(12,12),Vector2(12,-12),Vector2(-12,12),Vector2(-12,-12)]:
					var ground := PackedFloat32Array([0,0,0,0])
					spring.reset_samples(ground)
					for frame in 90: spring.solve(1.0/60.0,ground,load_vector.x,load_vector.y)
					car.pose(0.12,turn,spring.roll,spring.pitch,false,spring.offsets,spring.heave)
					for wheel in car.wheel_tyres:
						var transform := car.shell.global_transform.affine_inverse()*wheel.global_transform
						for v in vertices:
							var p := transform*v
							var outer := skin.panel_x(p)
							if outer>0.0:
								worst = maxf(worst,absf(p.x)-outer)
								samples += 1
	check(samples>0 and worst<=0.008,"tyre clearance at full steering travel")
	print("KX81_TYRES samples=",samples," worst_protrusion_m=",worst)

func tap(key: String) -> void:
	check(game.shop.buttons.has(key),"real workshop button "+key)
	if not game.shop.buttons.has(key): return
	for down in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = down
		touch.position = game.shop.buttons[key].get_center()
		root.push_input(touch,true)
	for frame in 3: await process_frame

func section_menu(n: int) -> void:
	while game.shop.page!="home":
		await tap("back")
	await tap("tab/"+str(n))


func group_menu(key: String) -> void:
	var target := 0 if key in ["repair","restore"] else (1 if key in ["paint","rims","aero","lights"] else 2)
	await section_menu(target)
	await tap("group/"+key)


func launch_route() -> void:
	await tap("drive")
	if game.shop.page!="routes":
		check(false,"route picker must open before launch")
		return
	await tap("launch")


func run() -> void:
	game = load("res://drive.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	for frame in 3: await process_frame
	var car := game.car
	geometry(car)
	clearance(car)
	game.ledger.balance = 300
	game.ledger.runs = 8
	for slot: String in ["rims","tires"]:
		await section_menu(1 if slot=="rims" else 2)
		await group_menu(""+slot)
		var part := car.wheel_alloys[0] if slot=="rims" else car.wheel_tyres[0]
		var options := car.rims if slot=="rims" else car.tyres
		for i in [1,2]:
			var id: String = Catalog.PARTS[slot][i][0]
			var before := game.ledger.balance
			await tap("item/"+str(i))
			check(part.mesh==options[id] and game.ledger.balance==before,"free preview "+id)
			await tap("commit")
			check(game.ledger.installed[slot]!=id and game.ledger.balance==before-Catalog.PARTS[slot][i][2],"purchase "+id)
			await tap("commit")
			check(game.ledger.installed[slot]==id and part.mesh==options[id],"install "+id)
	await launch_route()
	check(not game.in_garage and game.ledger.balance==137 and is_equal_approx(game.motion.tire_gain,1.25),"launch with original prices and grip")
	check(car.wheel_alloys[0].mesh==car.rims["silver"] and car.wheel_tyres[0].mesh==car.tyres["slick"],"road inherits installed wheels")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.35).timeout
	if not failed: print("WHEELS_TEST_OK")
	quit(1 if failed else 0)
