extends Node3D
## KX-81: exact owner-approved v5 mesh. Local -Z forward, lengths in metres.
const Model = preload("vehicles/Narek-KX81-v5.glb")
const WheelModel = preload("vehicles/KX81-Wheels.glb")
const Parts = preload("../garage/accessories.gd")
const Catalog = preload("../garage/catalog.gd")
const Suspension = preload("../driving/suspension.gd")
var shell := Node3D.new()
var wheels: Array[Node3D] = []
var spins: Array[Node3D] = []
var wheel_tyres: Array[MeshInstance3D] = []
var wheel_alloys: Array[MeshInstance3D] = []
var wheel_rotors: Array[MeshInstance3D] = []
var wheel_calipers: Array[MeshInstance3D] = []
var stock_alloys: Array[Mesh] = []
var materials: Dictionary = {}
var rust := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var chrome: ShaderMaterial
var brake: ShaderMaterial
var wear := Vector2(-1,-1)
var spin := 0.0
var ride_height := 0.0
var rims: Dictionary[String,Mesh] = {}
var tyres: Dictionary[String,Mesh] = {}
var aero := MeshInstance3D.new()
var kits := {}
var aero_finish: ShaderMaterial
var _wet_trim: Array[ShaderMaterial] = []
var _body_water := -1.0
var _cloud := -1.0

func _ready() -> void:
	add_child(shell)
	var asset := Model.instantiate()
	add_child(asset)
	var chassis := asset.find_child("Chassis",true,false) as Node3D
	chassis.reparent(shell,false)
	for child in chassis.get_children():
		var item := child as MeshInstance3D
		if item==null: continue
		var original := item.get_active_material(0) as StandardMaterial3D
		var role := original.resource_name
		materials[role] = item
		# All exterior pieces are defined in the same body space. Do not deform
		# local-coordinate interior props or turn opaque glass covers into solids.
		match role:
			"Body_Paint_Midnight_Titanium":
				rust.shader = preload("rust.gdshader")
				rust.set_shader_parameter("forest",preload("terrain/pine_impostors.png"))
				rust.set_shader_parameter("corrosion",preload("terrain/car_corrosion.png"))
				item.material_override = rust
			"Glazing_Smoked":
				glass.shader = preload("glass.gdshader")
				glass.set_shader_parameter("pines",preload("terrain/pine_impostors.png"))
				glass.set_shader_parameter("premium",true)
				glass.set_shader_parameter("kx81",true)
				glass.set_shader_parameter("roof_height",1.25)
				item.material_override = glass
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"Lamp_Clear_Cover":
				item.material_override = _coat(original,4)
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_:
				if role.begins_with("Interior_"): continue
				var optical := 0
				match role:
					"LED_Ruby_Red": optical = 1
					"LED_Cool_White": optical = 2
					"LED_Indicator": optical = 3
				var mat := _coat(original,optical)
				item.material_override = mat
				if role=="LED_Ruby_Red": brake=mat
				if role=="Anodized_Graphite": chrome=mat
	for material in [rust,glass]:
		for route_name: String in ["alpine","winter","japan"]:
			material.set_shader_parameter("sky_"+route_name,load("res://art/terrain/sky_"+route_name+".jpg"))
	# Blender exports one right-hand assembly in metres. Keep its PBR materials
	# attached to the shared meshes; repeated garage previews only swap resources.
	var options := WheelModel.instantiate()
	for entry: Array in Catalog.PARTS["rims"]:
		rims[entry[0]] = (options.find_child("Rim_"+entry[0],true,false) as MeshInstance3D).mesh
	for entry: Array in Catalog.PARTS["tires"]:
		tyres[entry[0]] = (options.find_child("Tyre_"+entry[0],true,false) as MeshInstance3D).mesh
		# The 44/255 mould is single-channel L8, sampled linearly on Mobile.
		# Its centre should reflect about 1% like v5 rubber under the bay lights.
		var rubber := tyres[entry[0]].surface_get_material(0) as StandardMaterial3D
		rubber.albedo_color = Color(0.060,0.066,0.077).linear_to_srgb()
		rubber.metallic_specular = 0.30
	var rotor := (options.find_child("Brake_Rotor",true,false) as MeshInstance3D).mesh
	options.free()
	# The exact four GLB pivot nodes become steering uprights. Spin is a separate
	# nested assembly: tyres, wheels and discs spin, calipers stay upright.
	var root_names := ["Wheel_FL","Wheel_RL","Wheel_FR","Wheel_RR"]
	for node_name: String in root_names:
		var wheel := asset.find_child(node_name,true,false) as Node3D
		wheel.reparent(self,false)
		wheels.append(wheel)
		var inset := Suspension.FRONT_INSET if wheel.position.z<0.0 else Suspension.REAR_INSET
		var side := signf(wheel.position.x)
		var turn_offset := Vector3(-side*inset,0,0)
		var rolling := Node3D.new()
		rolling.name = "RollingAssembly"
		wheel.add_child(rolling)
		rolling.position = turn_offset
		spins.append(rolling)
		for part in wheel.get_children():
			var mesh := part as MeshInstance3D
			if mesh==null: continue
			var material := mesh.get_active_material(0)
			var role := material.resource_name
			if role=="Brake_Caliper":
				mesh.position += turn_offset
				wheel_calipers.append(mesh)
			else:
				mesh.reparent(rolling,false)
				# Face the metalwork outwards. The directional tyre has lettering
				# on both sidewalls and rolls in the same direction on both sides.
				if role!="Tyre" and side<0.0:
					mesh.rotation.y = PI
				match role:
					"Tyre":
						mesh.mesh = tyres["factory"]
						wheel_tyres.append(mesh)
					"Wheel_Alloy":
						mesh.mesh = rims["steel"]
						wheel_alloys.append(mesh)
						stock_alloys.append(mesh.mesh)
					"Brake_Rotor":
						mesh.mesh = rotor
						wheel_rotors.append(mesh)
	asset.queue_free()
	shell.add_child(aero)
	aero_finish = ShaderMaterial.new()
	aero_finish.shader=preload("kx81_trim.gdshader")
	aero_finish.set_shader_parameter("vertex_tint",true)
	aero_finish.set_shader_parameter("base_color",Color.WHITE)
	aero_finish.set_shader_parameter("roughness",0.44)
	aero_finish.set_shader_parameter("metallic",0.23)
	aero.material_override=aero_finish
	_wet_trim.append(aero_finish)
	var shade := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.76,5.5)
	shade.mesh = plane
	shade.position.y = 0.019
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var soft := ShaderMaterial.new()
	soft.shader = preload("contact.gdshader")
	shade.material_override = soft
	add_child(shade)

func _coat(original: StandardMaterial3D, optical: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("kx81_cover.gdshader") if optical==4 else preload("kx81_trim.gdshader")
	m.set_shader_parameter("base_color",original.albedo_color)
	m.set_shader_parameter("metallic",original.metallic)
	m.set_shader_parameter("roughness",original.roughness)
	if optical!=4:
		m.set_shader_parameter("specular",original.metallic_specular)
		m.set_shader_parameter("coat",original.clearcoat if original.clearcoat_enabled else 0.0)
		m.set_shader_parameter("coat_roughness",original.clearcoat_roughness)
		m.set_shader_parameter("optical_role",optical)
	# Moisture coats the lamp cover, leaving the LEDs and projector underneath dry.
	if optical==4 or (optical==0 and original.resource_name!="Projector_Optic"):
		_wet_trim.append(m)
	return m

func set_route(route: int) -> void:
	for material in [rust,glass]: material.set_shader_parameter("route",route)
	# Bound sky textures for the clear-coat body and glazing, not every small part.

func set_weather(wetness: float, cloud: float) -> void:
	var water := clampf(wetness,0.0,1.0)
	var cover := clampf(cloud,0.0,1.0)
	if water!=_body_water:
		_body_water=water
		rust.set_shader_parameter("wetness",water)
		glass.set_shader_parameter("wetness",water)
		for material in _wet_trim:
			material.set_shader_parameter("wetness",water)
	if cover!=_cloud:
		_cloud=cover
		rust.set_shader_parameter("weather_cloud",cover)
		glass.set_shader_parameter("weather_cloud",cover)

func equip(fit: Dictionary, stage: int, indoor: bool) -> void:
	if indoor: set_weather(0.0,0.0)
	var lamp: int = Catalog.value(fit,"lights")
	rust.set_shader_parameter("enamel",Catalog.value(fit,"paint"))
	rust.set_shader_parameter("finish_level",float(stage))
	rust.set_shader_parameter("indoor",indoor)
	glass.set_shader_parameter("indoor",indoor)
	for role in ["LED_Ruby_Red","LED_Cool_White","LED_Indicator"]:
		materials[role].material_override.set_shader_parameter("lens_type",lamp)
	var alloy: Mesh = rims.get(fit.get("rims",""),rims["steel"])
	var tyre: Mesh = tyres.get(fit.get("tires",""),tyres["factory"])
	for i in wheels.size():
		wheel_alloys[i].mesh = alloy
		wheel_tyres[i].mesh = tyre
	var kit: int = Catalog.value(fit,"aero")
	if kit!=0 and not kits.has(kit): kits[kit]=Parts.kit(kit)
	aero.mesh=kits.get(kit,null)
	# Keep lowered fittings inside the v5 wheel-house travel envelope.
	ride_height=(float(Catalog.value(fit,"suspension"))-1.0)*0.036
	shell.position.y=ride_height

func pose(travel: float,wheel_angle: float,roll: float,pitch: float,stopping: bool,wheel_offsets := PackedFloat32Array(),heave := 0.0) -> void:
	spin=fmod(spin-travel/Suspension.RADIUS,TAU)
	for i in wheels.size():
		var w:=wheels[i]
		w.rotation=Vector3(0,-Suspension.visual_steering(wheel_angle) if w.position.z<0 else 0.0,0.0)
		spins[i].rotation.x=spin
		w.position.y=Suspension.WHEEL_Y+(wheel_offsets[i] if i<wheel_offsets.size() else 0.0)
	shell.position.y=ride_height+heave
	shell.rotation.z=roll
	shell.rotation.x=pitch
	brake.set_shader_parameter("braking",1.0 if stopping else 0.0)

func damage(left: int,right: int) -> void:
	var level := Vector2(minf(1.0,sqrt(left/80.0)),minf(1.0,sqrt(right/80.0)))
	if level==wear: return
	wear=level
	for item: MeshInstance3D in materials.values():
		if item.material_override is ShaderMaterial: item.material_override.set_shader_parameter("wear",wear)
	aero_finish.set_shader_parameter("wear",wear)
