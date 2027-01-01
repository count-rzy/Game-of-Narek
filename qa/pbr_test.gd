extends SceneTree
const Profile = preload("res://world/profile.gd")
const Sector = preload("res://world/sector.gd")
const Coupe = preload("res://art/coupe.gd")
const Fastback = preload("res://art/fastback.gd")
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
	var worst := -10.0
	var checked := 0
	for rims: String in ["steel","bronze","silver"]:
		for suspension: String in ["factory","firm","coil"]:
			car.equip({"rims":rims,"suspension":suspension},2,false)
			for turn: float in [-0.40,0.0,0.40]:
				for attitude: Vector2 in [Vector2.ZERO,Vector2(0.065,0.075),Vector2(-0.065,0.075),Vector2(0.065,-0.075),Vector2(-0.065,-0.075)]:
					car.spin=0.0
					car.pose(0.0,turn,attitude.x,attitude.y,false)
					var inverse: Transform3D=car.shell.transform.affine_inverse()
					var side_breach := -10.0
					for wheel: Node3D in car.wheels:
						var mesh := wheel.get_child(0) as MeshInstance3D
						check(is_equal_approx(absf(wheel.position.x),0.861) and is_equal_approx(wheel.position.y,0.348) and is_equal_approx(absf(wheel.position.z),1.39),"axle unchanged at full lock")
						check(is_equal_approx(mesh.position.x,-signf(wheel.position.x)*(Coupe.VISUAL_FRONT_OFFSET if wheel.position.z<0 else Coupe.VISUAL_REAR_OFFSET)) and is_equal_approx(mesh.scale.x,Coupe.VISUAL_WHEEL_WIDTH) and mesh.scale.y==1.0 and mesh.scale.z==1.0,"rim swap retains inward-only visual transform")
						var transform: Transform3D=inverse*wheel.transform*mesh.transform
						var verts: PackedVector3Array=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
						for i in range(0,verts.size(),2):
							var p: Vector3=transform*verts[i]
							var edge:=Fastback.underside(p.z)
							if p.y<=edge+0.004: continue
							var shoulder:=Fastback.profile(p.z).y-0.105
							var t:=clampf((p.y-edge)/maxf(0.001,shoulder-edge),0,1)
							var panel_x:=absf(Fastback.side_point(p.z,t,signf(p.x)).x)
							# A wheel can sit hidden behind the fender; its vertices
							# must never show through the exterior skin above the lip.
							side_breach=maxf(side_breach,absf(p.x)-panel_x)
							checked+=1
					worst=maxf(worst,side_breach)
					check(side_breach<=0.008,"visible panel intrusion %s %s lock %.2f roll/pitch %s: %.4f m" % [rims,suspension,turn,attitude,side_breach])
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
	for wheel in car.wheels:
		var mesh := wheel.get_child(0) as MeshInstance3D
		var data := mesh.mesh.surface_get_arrays(0)
		var rubber := 0
		var alloy := 0
		for c: Color in data[Mesh.ARRAY_COLOR]:
			if c.a<0.75: rubber+=1
			else: alloy+=1
		check(rubber>400 and alloy>100,"rubber and metal separated")
		check(mesh.material_override==car.wheel_finish,"shared wheel shader")
		check(is_equal_approx(absf(wheel.position.x),0.861) and is_equal_approx(wheel.position.y,0.348) and is_equal_approx(absf(wheel.position.z),1.39),"original axle hard-points")
	var body := car.shell.get_node("Weathered steel") as MeshInstance3D
	check(body.mesh.get_surface_count()==1,"single body draw surface")
	print("BODY_VERTICES ",body.mesh.surface_get_array_len(0))
	check(body.mesh.surface_get_array_len(0)<22000,"body vertex budget")
	var panes := car.shell.get_node("Glass") as MeshInstance3D
	check(panes.mesh.surface_get_array_len(0)>2000,"genuinely curved glass geometry")
	check(car.brake.get_shader_parameter("rectangular_lenses")==true,"prismatic rear light variant")
	check(car.brake.get_shader_parameter("sculpted_lenses")==true,"multi-role optical lenses enabled")
	check(car.glass.get_shader_parameter("premium")==true,"player glass uses photo reflections")
	check(car.chrome.get_shader_parameter("premium_trim")==true,"player trim uses material variation")
	for material in [car.glass,car.rust]:
		for route_name: String in ["alpine","winter","japan"]:
			check(material.get_shader_parameter("sky_"+route_name)==load("res://art/terrain/sky_"+route_name+".jpg"),"existing sky photo reused "+route_name)
	var optical := car.shell.get_node("Rear lights") as MeshInstance3D
	var red := 0
	var amber := 0
	var reverse := 0
	for c: Color in optical.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		if c.a<0.72: amber+=1
		elif c.a<0.92: reverse+=1
		else: red+=1
	check(red>0 and amber>0 and reverse>0,"three separate optical roles")
	var wheel_vertices := 0
	for wheel in car.wheels:
		var mesh := wheel.get_child(0) as MeshInstance3D
		wheel_vertices+=mesh.mesh.surface_get_array_len(0)
	print("PLAYER_WHEEL_VERTICES ",wheel_vertices)
	check(wheel_vertices<36000,"detailed four-wheel vertex budget")
	for v: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		check(v.is_finite() and absf(v.x)<1.10 and v.y<1.46 and v.z>-2.4 and v.z<2.4,"finite geometry within original silhouette envelope")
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
