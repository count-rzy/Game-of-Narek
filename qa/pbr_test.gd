extends SceneTree
const Profile = preload("res://world/profile.gd")
const Sector = preload("res://world/sector.gd")
const Coupe = preload("res://art/coupe.gd")
const Catalog = preload("res://garage/catalog.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL PBR ",label)
		failed=true

func run() -> void:
	var packed: Texture2D=preload("res://art/terrain/surface_pbr.png")
	var color: Texture2D=preload("res://art/terrain/surface_color.jpg")
	check(packed.get_size()==Vector2(1024,512) and color.get_size()==Vector2(1024,512),"mobile atlas size")
	for route in [Profile.ALPINE,Profile.WINTER,Profile.JAPAN]:
		var sector := Sector.new(route)
		for material in [sector.paint,sector.ground,sector.forest_floor]:
			check(material.get_shader_parameter("surface_pbr")==packed,"PBR resource bound")
			check(material.get_shader_parameter("surface_color")==color,"color resource bound")
		sector.free()
	var car := Coupe.new()
	root.add_child(car)
	await process_frame
	check(car.wheels.size()==4,"all four wheels")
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
	var body := car.shell.get_node("Weathered steel") as MeshInstance3D
	check(body.mesh.get_surface_count()==1,"single body draw surface")
	check(body.mesh.surface_get_array_len(0)<22000,"body vertex budget")
	car.queue_free()
	await process_frame
	if not failed: print("PBR_TEST_OK")
	quit(1 if failed else 0)
