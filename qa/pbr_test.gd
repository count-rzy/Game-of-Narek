extends SceneTree
const Profile = preload("res://world/profile.gd")
const Sector = preload("res://world/sector.gd")
const Coupe = preload("res://art/coupe.gd")
const Suspension = preload("res://driving/suspension.gd")
const Clearance = preload("res://art/kx81_clearance.gd")
const Batch = preload("res://art/mesh_builder.gd")
const Conifer = preload("res://world/conifer.gd")
const RockScan = preload("res://world/rock_scan.gd")
const Catalog = preload("res://garage/catalog.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL PBR ",label)
		failed=true

# Verify the actual scaled mesh vertices against the exterior sheet metal,
# rather than just checking the original axle positions. Front steering lock
# is ±0.40 rad from Drive; include lowered coilovers and suspension load.
func wheel_clearance(car: Node3D) -> void:
	var skin := Clearance.new(car.materials["Body_Paint_Midnight_Titanium"].mesh)
	var worst := -10.0
	var checked := 0
	for rim: String in ["steel","bronze","silver"]:
		for suspension: String in ["factory","firm","coil"]:
			var spring := Suspension.new()
			spring.configure(Catalog.value({"suspension":suspension},"suspension"))
			car.equip({"rims":rim,"suspension":suspension},2,false)
			for turn: float in [-0.40,0.0,0.40]:
				for loads: Vector2 in [Vector2.ZERO,Vector2(12,12),Vector2(-12,12),Vector2(12,-12),Vector2(-12,-12)]:
					# Solve attainable strut/heave/roll travel, rather than
					# assigning impossible combinations of independent angles.
					spring.reset_samples(PackedFloat32Array([0,0,0,0]))
					for i in 90: spring.solve(1.0/60.0,PackedFloat32Array([0,0,0,0]),loads.y,loads.x)
					car.spin=0
					car.pose(0,turn,spring.roll,spring.pitch,false,spring.offsets,spring.heave)
					for i in car.wheels.size():
						var wheel: Node3D=car.wheels[i]
						check(is_equal_approx(absf(wheel.position.x),Suspension.WHEEL_X) and is_equal_approx(absf(wheel.position.z),1.39),"actual v5 hardpoints")
						var side_breach: float=-10
						for mesh: MeshInstance3D in [car.wheel_tyres[i],car.wheel_alloys[i]]:
							var transform: Transform3D=car.shell.global_transform.affine_inverse()*mesh.global_transform
							var verts: PackedVector3Array=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
							for j in range(0,verts.size(),3):
								var q: Vector3=transform*verts[j]
								var outer:=skin.panel_x(q)
								if outer<=0.0: continue # genuine opening
								side_breach=maxf(side_breach,absf(q.x)-outer)
								checked+=1
						worst=maxf(worst,side_breach)
						check(side_breach<=0.008,"visible panel intrusion %s %s turn %.2f load %s: %.4f m" % [rim,suspension,turn,loads,side_breach])
	print("WHEEL_FIT sampled=",checked," worst visible protrusion=",worst," m")
	car.equip({},0,true)
	car.pose(0,0,0,0,false)

func run() -> void:
	var packed: Texture2D=preload("res://art/terrain/surface_pbr.png")
	var color: Texture2D=preload("res://art/terrain/surface_color.jpg")
	check(packed.get_size()==Vector2(1024,512) and color.get_size()==Vector2(1024,512),"mobile atlas size")
	for route in [Profile.ALPINE,Profile.WINTER,Profile.JAPAN]:
		var sector := Sector.new(route)
		check(sector.vegetation.get_shader_parameter("crowns")==preload("res://art/terrain/pine_impostors.png"),"photographic pine impostor LOD")
		for material in [sector.paint,sector.ground,sector.forest_floor]:
			check(material.get_shader_parameter("surface_pbr")==packed,"PBR resource bound")
			check(material.get_shader_parameter("surface_color")==color,"color resource bound")
		sector.free()
	var car := Coupe.new()
	root.add_child(car)
	await process_frame
	check(car.wheels.size()==4,"all four wheels")
	check(car.rust.get_shader_parameter("corrosion")==preload("res://art/terrain/car_corrosion.png"),"real corrosion map bound")
	var approved_hash: String=FileAccess.get_sha256("res://art/vehicles/Narek-KX81-v5.glb")
	check(approved_hash=="10cf0ab83de6b243aac6951ad3772ed1132fed5ea66152281f2ccb38fcb86440","exact user-approved GLB")
	var body: MeshInstance3D=car.materials["Body_Paint_Midnight_Titanium"]
	check(body.mesh.get_surface_count()==1 and body.mesh.surface_get_array_len(0)<28000,"batched detailed body vertex budget")
	var panes: MeshInstance3D=car.materials["Glazing_Smoked"]
	check(panes.mesh.surface_get_array_len(0)>1200,"genuinely curved glass geometry")
	check(car.glass.get_shader_parameter("premium")==true and car.glass.get_shader_parameter("kx81")==true,"player glass uses v5 photo reflections")
	for role: String in ["LED_Ruby_Red","LED_Cool_White","LED_Indicator"]:
		check(car.materials.has(role) and car.materials[role].mesh.surface_get_array_len(0)>0,"independent actual optical mesh "+role)
	for material in [car.glass,car.rust]:
		for route_name: String in ["alpine","winter","japan"]:
			check(material.get_shader_parameter("sky_"+route_name)==load("res://art/terrain/sky_"+route_name+".jpg"),"existing sky photo reused "+route_name)
	var wheel_vertices:=0
	var tyre_meshes: Array=[]
	for i in car.wheels.size():
		var wheel: Node3D=car.wheels[i]
		var tyre: MeshInstance3D=car.wheel_tyres[i]
		tyre_meshes.append(tyre.mesh)
		check(tyre.get_parent()==car.spins[i] and car.wheel_alloys[i].get_parent()==car.spins[i] and car.wheel_calipers[i].get_parent()==wheel,"independent rotor, tyre, alloy and non-rotating caliper")
		check(is_equal_approx(absf(wheel.position.x),0.896) and is_equal_approx(wheel.position.y,0.348) and is_equal_approx(absf(wheel.position.z),1.39),"v5 axle hardpoints")
		var box: AABB=tyre.mesh.get_aabb()
		check(absf(box.size.y-0.694)<0.002 and absf(box.size.z-0.694)<0.002 and box.size.x<0.260,"actual 347 mm tyre radius and width")
		for part in car.spins[i].get_children():
			wheel_vertices+=part.mesh.surface_get_array_len(0)
	print("PLAYER_WHEEL_VERTICES ",wheel_vertices)
	check(wheel_vertices<38000,"detailed four-wheel vertex budget")
	# All 27 cosmetic permutations, each across every restoration stage.
	var fit_count:=0
	for rim: String in ["steel","bronze","silver"]:
		for aero: String in ["stock","street","track"]:
			for lamp: String in ["classic","amber","led"]:
				for stage in [0,1,2]:
					car.equip({"rims":rim,"aero":aero,"lights":lamp,"paint":"blue"},stage,true)
					check((car.aero.mesh==null)==(aero=="stock"),"kit selectable and stock restored")
					check(car.rust.get_shader_parameter("finish_level")==float(stage) and car.rust.get_shader_parameter("enamel")==Catalog.value({"paint":"blue"},"paint"),"all restoration stages")
					check(car.brake.get_shader_parameter("lens_type")==Catalog.value({"lights":lamp},"lights"),"rear lamp selection")
					car.pose(0.18,0.30,0,0,true)
					check(car.brake.get_shader_parameter("braking")==1.0,"braking updates actual LED role")
					for i in 4:
						check(car.wheel_tyres[i].mesh==tyre_meshes[i],"rim swap preserves approved tyre")
						check((car.wheel_alloys[i].mesh==car.stock_alloys[i])==(rim=="steel"),"rim swap changes only alloy")
						check(car.wheel_calipers[i].get_parent()==car.wheels[i] and absf(car.wheel_calipers[i].rotation.x)<0.0001,"caliper steers without spinning")
					fit_count+=1
	print("KX81_EQUIPMENT_COMBINATIONS ",fit_count)
	car.damage(22,14)
	check(car.rust.get_shader_parameter("wear")==car.wear and car.brake.get_shader_parameter("wear")==car.wear,"same damage for painted skin and optics")
	car.damage(0,0)
	car.equip({},0,false)
	for v: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		check(v.is_finite() and absf(v.x)<1.12 and v.y<1.32 and absf(v.z)<2.42,"finite geometry within v5 silhouette envelope")
	wheel_clearance(car)
	var tree:=Batch.new()
	Conifer.grow(tree,Vector3.ZERO,10.0,true,750)
	print("TREE_VERTICES ",tree.verts.size())
	check(tree.verts.size()>1000 and tree.verts.size()<2300,"bounded spatial bough mesh")
	check(tree.uvs.size()==tree.verts.size(),"all bough vertices have UVs")
	check(preload("res://art/terrain/pine_bough_real.png").get_size()==Vector2(512,512),"bounded photographic branch atlas")
	check(preload("res://art/terrain/pine_bark_real.jpg").get_size()==Vector2(512,512),"bounded bark map")
	var rock := Batch.new()
	RockScan.append(rock,Vector3.ZERO,3.0,4.5,81,Color.WHITE)
	check(rock.verts.size()>=170 and rock.verts.size()<300,"real scan mobile vertices")
	check(rock.indices.size()>=1050 and rock.indices.size()<=1650,"bounded scan triangles")
	check(rock.normals.size()==rock.verts.size(),"all scan normals")
	for v: Vector3 in rock.verts:
		check(v.is_finite() and v.y>=-0.001 and v.y<=4.501,"bounded rock scan")
	car.queue_free()
	await process_frame
	if not failed: print("PBR_TEST_OK")
	quit(1 if failed else 0)
