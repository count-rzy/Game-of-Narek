extends Node3D

const Batch = preload("../art/mesh_builder.gd")
const Profile = preload("profile.gd")
const Conifer = preload("conifer.gd")
const RockScan = preload("rock_scan.gd")
const Sector = preload("sector.gd")
const Winter = preload("winter.gd")
const Japan = preload("japan.gd")
const Scenic = preload("scenic.gd")
const Surface = preload("road_surface.gd")
const POOL_SIZE := 10
const VARIANTS := 7
const LINE := Color("efe8cd")
const STEEL := Color("969692")
var rng := RandomNumberGenerator.new()
var templates := []
var slots: Array[Sector] = []
var origin := -9999
var skyline: MeshInstance3D
var route: int
var path: Profile
var weather: MultiMeshInstance3D
var particles: ShaderMaterial
var weather_time := 0.0
var rain_field: MultiMeshInstance3D
var rain_material: ShaderMaterial
var weather_sky: ShaderMaterial
var weather_environment: Environment
var weather_sun: DirectionalLight3D
var weather_rays: ShaderMaterial
var sky_base := {}
var cloud_applied := -1.0
var wet_applied := -1.0
var rain_applied := -1.0
var snow_applied := -1.0
var fog_applied := -1.0
var scenery_applied := -1.0
var quality_applied := -1
var clouds_texture: ImageTexture
var lanterns: Array[PackedVector3Array] = []
var lights: Array[OmniLight3D] = []
# Accumulated while baking a template; never allocated per driving frame.
var root_contacts := {}


func _init(track := Profile.ALPINE) -> void:
	route = track
	path = Profile.new(track)


func _ready() -> void:
	rng.seed = 1709
	_sky()
	_ridges()
	if route!=Profile.ALPINE:
		_falling_particles()
	if route!=Profile.WINTER:
		_rainfall()
	for variant in VARIANTS:
		templates.append(_template(variant))
	if route==Profile.JAPAN:
		for i in 6:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("ff913c")
			lamp.omni_range = 4.3
			lamp.omni_attenuation = 1.2
			lamp.light_specular = 0.62
			add_child(lamp)
			lights.append(lamp)
	for i in POOL_SIZE:
		var slot := Sector.new(route,clouds_texture)
		add_child(slot)
		slots.append(slot)
	follow(0.0)
	apply_weather(0.0,0.0,0.0,2)


func follow(distance: float) -> float:
	# One behind, the current span and eight ahead. Move the reference frame
	# at the same instant as the car and camera to keep coordinates small.
	var current := Profile.sector(distance)
	if current != origin:
		origin = current
		for i in range(current-1,current+POOL_SIZE-1):
			var slot := slots[posmod(i,POOL_SIZE)]
			if slot.index!=i:
				var variant := Scenic.variant_for(i,route)
				slot.assign(i,templates[variant],variant)
				if route==Profile.JAPAN:
					slot.place_lanterns(lanterns[variant])
			slot.position.z = (current-i)*Profile.SPAN
	var local_z := origin*Profile.SPAN-distance
	skyline.position.z = local_z
	# Distant ranges follow the broad pass centre/height, not the previous
	# near-zero road coordinates. They cannot swallow the new long curves.
	skyline.position.x = path.centre(distance)*0.62
	skyline.position.y = path.height_at(distance)*0.58
	if route==Profile.JAPAN:
		_light_street(current,local_z)
	return local_z


func _light_street(current: int, z: float) -> void:
	# Only the closest lanterns need to cast dynamic light. Distant lights
	# still use the emissive paper material, without extra scene nodes.
	var n := 0
	for i in range(current-1,current+2):
		var slot := slots[posmod(i,POOL_SIZE)]
		for point in slot.lanterns:
			var p := point+slot.position
			var gap := absf(z-p.z-1.0)
			if gap>=7.5:
				continue
			var lamp := lights[n]
			lamp.position = p
			lamp.light_energy = 2.2*(1.0-smoothstep(3.0,7.5,gap))
			lamp.show()
			n += 1
			if n==lights.size():
				return
	for i in range(n,lights.size()):
		lights[i].hide()


func _sky() -> void:
	var sky := Sky.new()
	var gradient := ShaderMaterial.new()
	gradient.shader = preload("photo_sky.gdshader")
	var sky_maps: Array[Texture2D] = [
		preload("../art/terrain/sky_alpine.jpg"),
		preload("../art/terrain/sky_winter.jpg"),
		preload("../art/terrain/sky_japan.jpg")]
	var sky_sun := [Vector2(0.599609,0.457031),Vector2(0.616211,0.458008),Vector2(0.595703,0.444336)]
	gradient.set_shader_parameter("panorama",sky_maps[route])
	gradient.set_shader_parameter("solar_uv",sky_sun[route])
	gradient.set_shader_parameter("route",route)
	var noise := FastNoiseLite.new()
	noise.seed = 2908
	noise.frequency = 0.037
	noise.fractal_octaves = 5
	var clouds := noise.get_seamless_image(256,256)
	clouds.generate_mipmaps()
	clouds_texture = ImageTexture.create_from_image(clouds)
	sky.sky_material = gradient
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.59
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color("aebcc7")
	env.fog_light_energy = 0.48
	env.fog_sun_scatter = 0.072
	env.fog_density = 0.00255
	env.fog_sky_affect = 0.02
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe4c4")
	sun.light_energy = 1.36
	sun.light_angular_distance = 0.72
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 78.0
	sun.directional_shadow_split_1 = 0.31
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.1
	sun.rotation_degrees = Vector3(-11,-143,0)
	if route==Profile.ALPINE:
		env.ambient_light_energy = 0.57
		env.fog_light_color = Color("a6b4bd")
		env.fog_light_energy = 0.46
		env.fog_density = 0.00185
		env.tonemap_exposure = 0.91
		sun.light_color = Color("ffe2b9")
		sun.light_energy = 1.65
		sun.light_specular = 0.48
	if route!=Profile.ALPINE:
		sun.light_angular_distance = 0.48
		env.glow_enabled = true
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		env.glow_hdr_threshold = 1.14
		env.glow_intensity = 0.14 if route==Profile.WINTER else 0.26
		env.glow_strength = 1.05
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.045
		env.adjustment_saturation = 0.91
		sun.shadow_blur = 1.4
		sun.directional_shadow_max_distance = 76.0
		sun.directional_shadow_split_1 = 0.30
		sun.directional_shadow_blend_splits = true
	if route==Profile.WINTER:
		env.fog_light_color = Color("b6c5d3")
		env.fog_light_energy = 0.59
		env.fog_density = 0.00112
		env.ambient_light_energy = 0.69
		env.tonemap_exposure = 0.78
		sun.light_color = Color("f9e8d5")
		sun.light_specular = 0.19
		sun.light_energy = 1.40
		sun.rotation_degrees = Vector3(-11,-155,0)
	elif route==Profile.JAPAN:
		env.fog_light_color = Color("d2a68a")
		env.fog_light_energy = 0.64
		env.fog_sun_scatter = 0.085
		env.fog_density = 0.00245
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("aaa4b2")
		env.ambient_light_sky_contribution = 0.20
		env.ambient_light_energy = 0.51
		env.tonemap_exposure = 0.88
		sun.light_color = Color("ffd4a5")
		sun.light_specular = 0.65
		sun.light_energy = 2.15
		sun.rotation_degrees = Vector3(-8.65,174.55,0)
	add_child(sun)
	gradient.set_shader_parameter("solar_dir",sun.basis.z.normalized())
	weather_sky=gradient
	weather_environment=env
	weather_sun=sun
	sky_base={
		"ambient":env.ambient_light_energy,"sun":sun.light_energy,"sun_specular":sun.light_specular,
		"sun_color":sun.light_color,"fog_color":env.fog_light_color,
		"fog_density":env.fog_density,"fog_energy":env.fog_light_energy,
		"scatter":env.fog_sun_scatter,"exposure":env.tonemap_exposure,
		"glow":env.glow_intensity,"ambient_color":env.ambient_light_color
	}
	if route!=Profile.ALPINE and RenderingServer.get_current_rendering_method()!="gl_compatibility":
		var air := MeshInstance3D.new()
		var veil := QuadMesh.new()
		veil.size = Vector2(2,2)
		air.mesh = veil
		air.extra_cull_margin = 200.0
		air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rays := ShaderMaterial.new()
		rays.shader = preload("sunlight.gdshader")
		rays.set_shader_parameter("sun_direction",sun.basis.z)
		rays.set_shader_parameter("winter",route==Profile.WINTER)
		weather_rays=rays
		rays.render_priority = 10
		air.material_override = rays
		add_child(air)


func _ridges() -> void:
	var m := Batch.new()
	if route==Profile.WINTER:
		Winter.new().ridges(m)
		var ice := ShaderMaterial.new()
		ice.shader = preload("winter_ridge.gdshader")
		ice.set_shader_parameter("cliff",preload("../art/terrain/rock_face_diff_1k.jpg"))
		ice.set_shader_parameter("soil",preload("../art/terrain/forest_floor_diff_1k.jpg"))
		ice.set_shader_parameter("noise_map",clouds_texture)
		skyline = m.bake(self,"Summits",ice,false)
		return
	if route==Profile.JAPAN:
		_volcano(m)
		var dusk := ShaderMaterial.new()
		dusk.shader = preload("fuji.gdshader")
		dusk.set_shader_parameter("noise_map",clouds_texture)
		skyline = m.bake(self,"Fuji",dusk,false)
		return
	_mountain_ranges(m,false)
	var highland := ShaderMaterial.new()
	highland.shader=preload("highland.gdshader")
	highland.set_shader_parameter("rock",preload("../art/terrain/rock_face_diff_1k.jpg"))
	highland.set_shader_parameter("soil",preload("../art/terrain/forest_floor_diff_1k.jpg"))
	highland.set_shader_parameter("noise_map",clouds_texture)
	skyline=m.bake(self,"Highlands",highland,false)


# Three independent massifs plus the foreground spurs, sharing one draw call.
# The angular silhouettes are sculpted with asymmetric summits and continuous
# eroded ridges, not repeated cones. Local normals follow the real surface.
func _mountain_ranges(m: RefCounted, snowy: bool) -> void:
	var erosion := FastNoiseLite.new()
	erosion.seed=60317 if snowy else 63014
	erosion.frequency=0.021
	erosion.fractal_octaves=5
	erosion.fractal_gain=0.49
	var fine := FastNoiseLite.new()
	fine.seed=9921 if snowy else 51390
	fine.frequency=0.071
	fine.fractal_octaves=3
	# [azimuth, apparent summit height, angular half-width] per layer.
	# Silhouette intentionally offsets peaks rather than evenly spacing them.
	var alpine_peaks := [
		[Vector3(-0.93,0.27,0.32),Vector3(-0.55,0.35,0.33),Vector3(-0.30,0.42,0.22),Vector3(0.12,0.31,0.32),Vector3(0.42,0.38,0.24),Vector3(0.81,0.29,0.31)],
		[Vector3(-0.96,0.28,0.37),Vector3(-0.60,0.34,0.34),Vector3(-0.23,0.27,0.30),Vector3(0.30,0.32,0.30),Vector3(0.62,0.37,0.27),Vector3(0.94,0.25,0.29)],
		[Vector3(-1.08,0.31,0.47),Vector3(-0.70,0.30,0.38),Vector3(0.50,0.25,0.31),Vector3(0.85,0.32,0.39),Vector3(1.18,0.26,0.43)]
	]
	var winter_peaks := [
		[Vector3(-0.84,0.34,0.29),Vector3(-0.38,0.46,0.25),Vector3(-0.10,0.29,0.27),Vector3(0.27,0.38,0.28),Vector3(0.48,0.44,0.22),Vector3(0.95,0.31,0.35)],
		[Vector3(-0.87,0.32,0.37),Vector3(-0.49,0.38,0.31),Vector3(-0.22,0.26,0.23),Vector3(0.34,0.32,0.29),Vector3(0.67,0.38,0.27),Vector3(1.05,0.30,0.34)],
		[Vector3(-0.96,0.33,0.34),Vector3(-0.61,0.32,0.32),Vector3(0.56,0.30,0.32),Vector3(0.98,0.34,0.36)]
	]
	var peaks: Array = winter_peaks if snowy else alpine_peaks
	for layer in 3:
		var radius: float = [650.0,408.0,222.0][layer]
		var columns: int = [188,180,160][layer]
		var rows: int = [15,17,15][layer]
		var grid: Array[PackedVector3Array] = []
		for j in range(columns+1):
			var a := lerpf(-1.55,1.55,float(j)/columns)
			var along := a*radius
			var ridge := 0.095+0.045*erosion.get_noise_2d(along,layer*91.0)
			for peak: Vector3 in peaks[layer]:
				var w := peak.z*(0.82 if a<peak.x else 1.16)
				var f := absf(a-peak.x)/w
				var profile := pow(clampf(1.0-f,0.0,1.0),0.72)+0.24*exp(-f*f*1.7)
				ridge = maxf(ridge,0.075+peak.y*profile*0.78)
			var crest_noise := erosion.get_noise_2d(along*1.7,120.0+layer*83.0)*0.058
			crest_noise += fine.get_noise_2d(along,layer*172.0)*0.020
			ridge = (ridge+crest_noise)*0.68
			var row := PackedVector3Array()
			for k in range(rows+1):
				var t := float(k)/rows
				var bend := 0.068*sin(a*6.2+layer*1.15)*(1.0-t)
				var angle := a+bend
				# Foreground floor gradually becomes a steep flank, then a
				# shoulder that falls away on the unseen back of the ridge.
				var r := radius*(0.50+0.56*t)
				var x := sin(angle)*r
				var z := -cos(angle)*r
				var slope_t := clampf(t/0.83,0.0,1.0)
				var envelope := pow(slope_t,1.24)*(1.0-0.16*smoothstep(0.83,1.0,t))
				var drift := erosion.get_noise_2d(x*0.67,z*0.41+layer*87.0)
				var fold := 1.0-absf(erosion.get_noise_2d(x*1.46+z*0.34,z*0.71+layer*50.0))
				var vein := fine.get_noise_2d(x+0.54*z,z*0.71)
				var relief := drift*0.060+(fold-0.64)*0.073+vein*0.028
				var y := -9.0+radius*(ridge*envelope+relief*sin(PI*slope_t)*0.55)
				# Two nearer ranges frame the road without intersecting its
				# drivable strip as it traverses different streamed sectors.
				if layer>0:
					var gap := smoothstep(49.0,118.0,absf(x))
					y=lerpf(-12.0,y,gap)
				row.append(Vector3(x,y,z))
			grid.append(row)
		_heightfield(m,grid,false,Color(float(layer)*0.5,0.0,0.0,1.0))


func _heightfield(m: RefCounted, rows: Array[PackedVector3Array], flip: bool, tint := Color.WHITE) -> void:
	var stride := rows[0].size()
	var start: int=m.verts.size()
	for i in rows.size():
		for j in stride:
			var a := rows[mini(i+1,rows.size()-1)][j]-rows[maxi(i-1,0)][j]
			var b := rows[i][mini(j+1,stride-1)]-rows[i][maxi(j-1,0)]
			var normal := a.cross(b).normalized()
			if normal.y<0: normal=-normal
			m.verts.append(rows[i][j])
			m.normals.append(normal)
			m.colours.append(tint)
			if i>0 and j>0:
				var k := start+i*stride+j
				if flip:
					m.indices.append_array([k-stride-1,k-1,k,k-stride-1,k,k-stride])
				else:
					m.indices.append_array([k-stride-1,k,k-1,k-stride-1,k-stride,k])


func _volcano(m: RefCounted) -> void:
	# A fluted cone with a flat summit and an irregular snowline.
	var last := PackedVector3Array()
	for j in range(-100,101):
		var t := j/100.0
		var height := 104.0*pow(1.0-maxf(0.0,absf(t)-0.041),2.15)
		var snow := 78.0+sin(j*1.4)*3.0+rng.randf_range(-7,7)
		var column := PackedVector3Array()
		for k in 3:
			var y: float = [-15.0,minf(snow,height),height][k]
			var ridge := sin(j*2.8)*1.2+sin(j*0.68)*3.0
			column.append(Vector3(-89+t*(347-y*0.40),y,-490+0.6*(height-y)+ridge))
		if j> -100:
			for k in 2:
				if column[k]==column[k+1] and last[k]==last[k+1]:
					continue
				var tint := Color("ffece1") if k==1 else Color("495270")
				m.face(last[k],column[k],column[k+1],last[k+1],tint)
		last = column
	for layer in 2:
		var old := Vector3.ZERO
		for j in range(-100,101):
			var h := 23.0+layer*12+sin(j*0.31)*5.0+sin(j*0.73)*3.0+rng.randf_range(-2,2)
			var crest := Vector3(6*j,h,-372-layer*52)
			if j> -100:
				m.face(Vector3(old.x,-5,old.z),Vector3(crest.x,-5,crest.z),crest,old,Color("364459"))
			old = crest


func _falling_particles() -> void:
	# All flakes or petals share one draw call. Their position is a function of
	# distance and simulation time, independent of the sector origin.
	var seeds := RandomNumberGenerator.new()
	seeds.seed = 824
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.use_custom_data = true
	field.mesh = QuadMesh.new()
	field.instance_count = 2300 if route==Profile.WINTER else 340
	for i in field.instance_count:
		field.set_instance_transform(i,Transform3D.IDENTITY)
		field.set_instance_custom_data(i,Color(seeds.randf(),seeds.randf(),seeds.randf(),seeds.randf()))
	particles = ShaderMaterial.new()
	particles.shader = preload("weather.gdshader")
	particles.set_shader_parameter("winter",route==Profile.WINTER)
	weather = MultiMeshInstance3D.new()
	weather.multimesh = field
	weather.material_override = particles
	weather.custom_aabb = AABB(Vector3(-28,-4,-40),Vector3(56,23,50))
	weather.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(weather)


func _rainfall() -> void:
	# One reusable billboard batch; no sprites/nodes allocated while driving.
	var random := RandomNumberGenerator.new()
	random.seed=8124+route*47
	var field := MultiMesh.new()
	field.transform_format=MultiMesh.TRANSFORM_3D
	field.use_custom_data=true
	field.mesh=QuadMesh.new()
	field.instance_count=650
	for i in field.instance_count:
		field.set_instance_transform(i,Transform3D.IDENTITY)
		field.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
	field.visible_instance_count=0
	rain_material=ShaderMaterial.new()
	rain_material.shader=preload("rain.gdshader")
	rain_field=MultiMeshInstance3D.new()
	rain_field.multimesh=field
	rain_field.material_override=rain_material
	rain_field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_field.custom_aabb=AABB(Vector3(-17,-3,-27),Vector3(34,16,36))
	rain_field.hide()
	add_child(rain_field)


func apply_weather(cloud: float,rain: float,wetness: float,quality: int,
		snow := 0.32,fog := 0.0,scenery := 0.0) -> void:
	# The simulation owns the continuous values. Throttle small uniform
	# changes, especially sky radiance rebuilds; never let quality alter weather.
	cloud=clampf(cloud,0.0,1.0)
	rain=0.0 if route==Profile.WINTER else clampf(rain,0.0,1.0)
	wetness=clampf(wetness,0.0,1.0)
	quality=clampi(quality,0,2)
	var cloud_changed := _changed(cloud,cloud_applied,0.025)
	if cloud_changed:
		cloud_applied=cloud
		if weather_sky:
			weather_sky.set_shader_parameter("overcast",cloud)
			weather_environment.ambient_light_energy=lerpf(sky_base.ambient,sky_base.ambient+0.15,cloud)
			weather_environment.ambient_light_color=sky_base.ambient_color.lerp(Color("9baec3"),cloud*0.60)
			weather_environment.tonemap_exposure=lerpf(sky_base.exposure,sky_base.exposure*0.88,cloud)
			weather_environment.fog_light_color=sky_base.fog_color.lerp(Color("8093a7"),cloud*0.80)
			weather_environment.fog_light_energy=lerpf(sky_base.fog_energy,0.72,cloud)
			weather_environment.fog_sun_scatter=lerpf(sky_base.scatter,0.008,cloud)
			weather_environment.glow_intensity=lerpf(sky_base.glow,sky_base.glow*0.44,cloud)
			weather_sun.light_energy=lerpf(sky_base.sun,sky_base.sun*0.24,cloud)
			weather_sun.light_specular=lerpf(sky_base.sun_specular,sky_base.sun_specular*0.055,cloud)
			weather_sun.light_color=sky_base.sun_color.lerp(Color("aec6df"),cloud*0.77)
			if weather_rays: weather_rays.set_shader_parameter("overcast",cloud)
		for slot in slots:
			slot.ground.set_shader_parameter("weather_cloud",cloud)
	fog=clampf(fog,0.0,1.0)
	if cloud_changed or _changed(fog,fog_applied,0.01):
		fog_applied=fog
		# A separate bank of fog crosses the route after peak rainfall.
		# Limit extinction to keep traffic visible at braking distance.
		var density := lerpf(sky_base.fog_density,0.0047 if route==Profile.WINTER else 0.0064,cloud)
		weather_environment.fog_density=lerpf(density,0.0115,fog)
		weather_environment.fog_sky_affect=lerpf(0.02,0.48,fog)
	scenery=0.0 if route==Profile.WINTER else clampf(scenery,0.0,1.0)
	if _changed(scenery,scenery_applied,0.02):
		scenery_applied=scenery
		for slot in slots:
			slot.set_dampness(scenery)
	if _changed(wetness,wet_applied,0.015):
		wet_applied=wetness
		for slot in slots:
			slot.ground.set_shader_parameter("weather_wetness",wetness)
			if slot.reflections: slot.reflections.set_shader_parameter("weather_wetness",wetness)
	if route==Profile.WINTER:
		snow=clampf(snow,0.0,1.0)
		if quality!=quality_applied or _changed(snow,snow_applied,0.01):
			snow_applied=snow
			var flakes := 0 if quality==0 else (1400 if quality==1 else weather.multimesh.instance_count)
			weather.multimesh.visible_instance_count=roundi(flakes*snow)
			weather.visible=weather.multimesh.visible_instance_count>0
			particles.set_shader_parameter("squall",snow)
	elif rain_field and (_changed(rain,rain_applied,0.015) or quality!=quality_applied):
		var budget := 0 if quality==0 else (220 if quality==1 else 650)
		rain_field.multimesh.visible_instance_count=roundi(budget*rain)
		rain_field.visible=rain_field.multimesh.visible_instance_count>0
		rain_material.set_shader_parameter("strength",rain)
		rain_applied=rain
	quality_applied=quality


static func _changed(value: float,prev: float,threshold: float) -> bool:
	# Flush exact endpoints, even after a slow fade below the threshold.
	return absf(value-prev)>=threshold or ((value==0.0 or value==1.0) and value!=prev)


func weather_at(pos: Vector3,distance: float,dt: float)->void:
	weather_time+=dt
	if weather and weather.visible:
		weather.position=pos
		particles.set_shader_parameter("clock",weather_time)
		particles.set_shader_parameter("travel",fmod(distance,44.0))
	if rain_field and rain_field.visible:
		rain_field.position=pos
		rain_material.set_shader_parameter("clock",weather_time)
		rain_material.set_shader_parameter("travel",fmod(distance,32.0))


func _template(variant: int) -> Array:
	var road := Batch.new()
	var deco := Batch.new()
	var trees := Batch.new()
	var distant := Batch.new()
	var terrain := Batch.new()
	root_contacts.clear()
	Surface.append_mesh(road,route,variant)
	var dry := variant in [2,5]
	var bridge := Scenic.bridge(route,variant)
	var open := route==Profile.ALPINE and variant in [1,4]
	var verge := Color("796b4b") if dry else Color("606c45")
	verge.a = 0.5
	for d in range(0,Profile.SPAN,Profile.STEP):
		var a := Vector3(0,0,-d)
		var b := Vector3(0,0,-d-Profile.STEP)
		if route==Profile.JAPAN:
			_street(deco,terrain,a,b,d,variant)
			continue
		if d%10<4:
			_strip(deco,a,b,0,0.15,Color("fbbc4e") if route==Profile.WINTER else LINE,0.014,variant)
		for side: int in [-1,1]:
			_strip(deco,a,b,side*4.88,0.128,LINE,0.014,variant)
			var snow := route==Profile.WINTER
			_strip(deco,a,b,side*5.56,0.65,Color("e1eafa") if snow else Color("a28e75"),-0.012,variant)
			var x := Vector3.RIGHT*side
			if not snow and not bridge:
				var spans := [5.6,6.6,8.4,10.5,12.0,14.0,16.5,19.0,22.0,25.0,30.0,36.0,44.0,52.0,64.0,82.0]
				for v in range(spans.size()-1):
					var l: float=spans[v]
					var r: float=spans[v+1]
					var pa := _verge_height(l,d,variant,side)
					var pb := _verge_height(r,d,variant,side)
					var pc := _verge_height(r,d+Profile.STEP,variant,side)
					var pd := _verge_height(l,d+Profile.STEP,variant,side)
					var shade := 0.90+0.12*sin(d*0.16+l*0.10+side+variant)
					var tint := Color(verge.r*shade,verge.g*shade,verge.b*shade,0.5)
					var rock_side := (variant==2 and side<0) or (variant==5 and side>0) or (variant in [0,6] and side<0)
					if rock_side and l>=10.5:
						var mix_rock := smoothstep(0.45,2.5,maxf(pa,pb))
						tint=tint.lerp(Color(0.39,0.36,0.32,0.05),mix_rock)
					terrain.face(a+x*l+Vector3.UP*pa,a+x*r+Vector3.UP*pb,b+x*r+Vector3.UP*pc,b+x*l+Vector3.UP*pd,tint)
			if not snow and not bridge and d%8==0:
				# Angular gravel at the outer shoulder, bounded and deterministic.
				for j in 3:
					var z := a.z-0.4-j*1.13
					var offset := 6.28+0.39*j+0.16*sin(float(d+variant))
					var at := Vector3(side*offset,-0.025,z)
					var size := 0.09+0.045*j
					deco.cylinder(at+Vector3.UP*size*0.2,Vector3.UP,size*0.68,size,size*0.54,Color("80766b",0.85),5)
			if not snow and not bridge and d%10==0:
				var post := a+x*6.12
				deco.box(post+Vector3.UP*0.48,Vector3(0.14,0.96,0.14),LINE)
				deco.box(post+Vector3.UP*0.79,Vector3(0.15,0.21,0.15),Color("222528"))
				deco.box(post+Vector3(0,0.79,0.08),Vector3(0.103,0.11,0.02),Color("f88921"))
			if d%4==0:
				deco.box(a+x*5.83+Vector3.UP*0.32,Vector3(0.13,0.68,0.15),STEEL)
				deco.box(a+x*5.635+Vector3.UP*0.54,Vector3(0.026,0.316,0.075),Color("68696a"))
				for y: float in [0.46,0.62]:
					deco.cylinder(a+x*5.611+Vector3.UP*y,x,0.028,0.027,0.027,Color("c1c1b7"),6)
			for y: float in [0.46,0.62]:
				var off := x*5.74+Vector3.UP*y
				_folded_rail(deco,a+off,b+off,STEEL if y>0.5 else Color("676761"))
			if d%10==0:
				deco.box(a+x*5.67+Vector3.UP*0.62,Vector3(0.051,0.125,0.23),Color("ff8b25"))
			if snow or bridge or d%4!=0:
				continue
			var cliff := (variant==2 and side<0) or (variant==5 and side>0)
			var grove := sin(d*0.134+variant*1.8+side*0.73)
			var count := 1 if open or cliff else (2 if dry else (3 if grove<0.2 else 4))
			for k in count:
				var p := a+x*rng.randf_range(27.0 if open or cliff else 9.8,52.0 if open else 37.0)+Vector3.FORWARD*rng.randf_range(0,4)
				var h := rng.randf_range(4.8,11.0) if open else rng.randf_range(5.2,21.0)
				if k==0 and grove>0.42: h *= 0.61
				p.y=_verge_height(absf(p.x),-p.z,variant,side)-0.14
				_pine(trees,distant,p,h,dry and k==0)
			if (variant in [0,6] and side==-1) or (cliff and d%8==0):
				var rock := a+x*rng.randf_range(13,23)
				var h := rng.randf_range(3.8,7.0) if not cliff else rng.randf_range(2.0,4.3)
				# Rooted talus fragments at the cut's toe replace the giant floating blobs.
				rock.x=side*(9.2+fmod(absf(rock.x),2.6))
				rock.y=_verge_height(absf(rock.x),-rock.z,variant,side)-0.25
				if d%12==0:
					_boulder(terrain,rock,h*0.21)
					_register_root(rock,1.3)
				var chip := rock+Vector3(side*2.1,0,-0.85)
				chip.y=_verge_height(absf(chip.x),-chip.z,variant,side)-0.18
				_boulder(terrain,chip,h*0.10)
			if not cliff or d%12==0:
				_grass(terrain,a,x,variant)
			if not cliff and d%12==0:
				_verge_debris(terrain, a, side, variant)
			if not open and not cliff:
				_understory(trees,distant,a,x,d,variant)
	var blossoms: ArrayMesh
	if route==Profile.JAPAN:
		var village := Japan.new()
		village.populate(deco,trees,distant,variant)
		lanterns.append(village.lanterns)
		blossoms = village.blossoms.to_mesh()
		if Scenic.rural(route,variant): Scenic.rural_fields(terrain,deco,variant)
	elif bridge:
		Scenic.gorge(terrain,deco,route==Profile.WINTER)
		# Only the approaches have trees. The midspan is open water and rock.
		for side in [-1,1]:
			for d: float in [4.0,8.0,93.0,97.0]:
				var x: float=side*(17.5+float(posmod(int(d),7)))
				var p := Vector3(x,Scenic.valley_ground(x,d,route==Profile.WINTER)-0.12,-d)
				_pine(trees,distant,p,8.0+posmod(int(d),5),false)
			# A few firmly rooted shrubs and weathered rocks on irregular banks.
			for j in 6:
				var d := 24.0+2.6*sin(j*1.29) if j%2==0 else 76.0+2.1*cos(j*1.31)
				var x: float = side*(13.4+j*8.2)
				var p := Vector3(x,Scenic.valley_ground(x,d,route==Profile.WINTER)-0.14,-d)
				_pine(trees,distant,p,2.8+0.58*(j%4),false)
				var rock := p+Vector3(side*2.8,0,3.2)
				rock.y=Scenic.valley_ground(rock.x,-rock.z,route==Profile.WINTER)-0.16
				_boulder(terrain,rock,1.1+0.36*(j%4))
	elif route==Profile.WINTER:
		Winter.new().populate(deco,terrain,trees,distant,variant)
	elif not open:
		_pole(deco,Vector3.ZERO)
		_pole(deco,Vector3(0,0,-50))
	if route!=Profile.JAPAN:
		_marker(deco)
	if route==Profile.ALPINE:
		_bake_root_ao(terrain)
	root_contacts.clear()
	var meshes := [road.to_mesh(),deco.to_mesh(),terrain.to_mesh(),trees.to_mesh(),distant.to_mesh()]
	if blossoms:
		meshes.append(blossoms)
	return meshes


func _marker(deco: RefCounted) -> void:
	# Real reflective kilometre marker: rolled edge, mounting bolts and post.
	var p := Vector3(6.9,1.65,0)
	deco.box(p-Vector3(0,0.79,0.06),Vector3(0.09,1.42,0.09),STEEL)
	deco.box(p,Vector3(1.42,0.60,0.067),Color("344853"))
	deco.box(p+Vector3(0,0,0.042),Vector3(1.35,0.54,0.018),Color("235669"))
	for sign_y: float in [-0.254,0.254]:
		deco.box(p+Vector3(0,sign_y,0.054),Vector3(1.34,0.015,0.007),LINE)
	for sign_x: float in [-0.662,0.662]:
		deco.box(p+Vector3(sign_x,0,0.054),Vector3(0.016,0.52,0.007),LINE)
		deco.cylinder(p+Vector3(sign_x*0.88,0.19,0.058),Vector3.BACK,0.008,0.016,0.016,STEEL,6)


func _folded_rail(m: RefCounted,a: Vector3,b: Vector3,tint: Color) -> void:
	# Pressed metal section with small bevels rather than a sharp extruded box.
	var profile := [Vector2(-0.036,-0.08),Vector2(0.036,-0.08),Vector2(0.055,-0.055),Vector2(0.055,0.055),Vector2(0.036,0.08),Vector2(-0.036,0.08),Vector2(-0.055,0.055),Vector2(-0.055,-0.055)]
	for j in profile.size():
		var u: Vector2=profile[j]
		var v: Vector2=profile[(j+1)%profile.size()]
		m.face(a+Vector3(u.x,u.y,0),b+Vector3(u.x,u.y,0),b+Vector3(v.x,v.y,0),a+Vector3(v.x,v.y,0),tint)


func _register_root(p: Vector3, radius: float) -> void:
	# Small offline spatial hash: shade the actual ground vertices, no decal,
	# draw call, AO pass or texture allocation while driving.
	var low := Vector2i(floori((p.x-radius)/4.0),floori((p.z-radius)/4.0))
	var high := Vector2i(floori((p.x+radius)/4.0),floori((p.z+radius)/4.0))
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var key := Vector2i(x,z)
			if not root_contacts.has(key): root_contacts[key]=[]
			root_contacts[key].append(Vector3(p.x,p.z,radius))


func _bake_root_ao(terrain: RefCounted) -> void:
	for i in terrain.verts.size():
		var c: Color=terrain.colours[i]
		if c.a<0.44 or c.a>0.56: continue
		var p: Vector3=terrain.verts[i]
		var key := Vector2i(floori(p.x/4.0),floori(p.z/4.0))
		if not root_contacts.has(key): continue
		var occlusion := 0.0
		for root_pos: Vector3 in root_contacts[key]:
			var d := Vector2(p.x-root_pos.x,p.z-root_pos.y).length()
			occlusion=maxf(occlusion,(1.0-smoothstep(0.12,root_pos.z,d))*0.43)
		var fade := smoothstep(0.0,3.0,minf(-p.z,100.0+p.z))
		terrain.colours[i]=Color(c.r*(1.0-occlusion*fade),c.g*(1.0-occlusion*fade),c.b*(1.0-occlusion*fade),c.a)


func _verge_debris(terrain: RefCounted,a: Vector3,side: int,variant: int) -> void:
	# Sparse small broken branches / weathered stone clusters outside collision.
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed=hash(Vector3i(roundi(-a.z),side,variant))
	for k in 3:
		var x := side*local_rng.randf_range(6.45,10.4)
		var d := -a.z+local_rng.randf_range(0.3,3.7)
		if d>98.0: continue
		var at := Vector3(x,_verge_height(absf(x),d,variant,side)-0.025,-d)
		var r := local_rng.randf_range(0.09,0.25)
		var h := r*local_rng.randf_range(0.55,1.0)
		terrain.cylinder(at+Vector3.UP*h*0.25,Vector3.UP,h,r,r*0.68,Color(0.42,0.40,0.37,0.05),5)
	if local_rng.randf()<0.6:
		var x := side*local_rng.randf_range(10.0,13.0)
		var d := -a.z+1.0
		var p := Vector3(x,_verge_height(absf(x),d,variant,side)+0.045,-d)
		var q := p+Vector3(side*0.42,0,-local_rng.randf_range(0.45,1.45))
		q.y=_verge_height(absf(q.x),-q.z,variant,side)+0.06
		terrain.beam(p,q,0.10,0.095,Color(0.17,0.105,0.055,0.82))
		terrain.beam(p.lerp(q,0.44),p.lerp(q,0.44)+Vector3(-side*0.26,0.18,-0.23),0.047,0.047,Color(0.24,0.16,0.09,0.82))


func _street(m: RefCounted, terrain: RefCounted, a: Vector3, b: Vector3, d: int, variant: int) -> void:
	if d in [46,50] and not Scenic.rural(route,variant):
		for j in range(-6,7):
			_strip(m,a,b,j*0.48,0.28,LINE,0.014,variant)
	else:
		_strip(m,a,b,0.0,0.108,Color("ffa132"),0.014,variant)
	for side: int in [-1,1]:
		_strip(m,a,b,side*(path.width-0.31),0.115,LINE,0.014,variant)
		_strip(m,a,b,side*(path.width-0.105),0.21,Color("666375"),0.014,variant)
		var country := Scenic.rural(route,variant)
		var f0 := smoothstep(0.0,12.0,minf(d,100-d)) if country else 0.0
		var f1 := smoothstep(0.0,12.0,minf(d+Profile.STEP,100-d-Profile.STEP)) if country else 0.0
		var curb := Vector3.RIGHT*side*path.width
		var outer0 := Vector3.RIGHT*side*lerpf(5.75,4.35,f0)
		var outer1 := Vector3.RIGHT*side*lerpf(5.75,4.35,f1)
		var lift0 := Vector3.UP*lerpf(0.15,0.045,f0)
		var lift1 := Vector3.UP*lerpf(0.15,0.045,f1)
		m.face(a+curb,b+curb,b+curb+lift1,a+curb+lift0,Color("9b8b83"))
		m.face(a+curb+lift0,a+outer0+lift0,b+outer1+lift1,b+curb+lift1,Color("a19691").lerp(Color("8d8b6d"),f0))
		m.face(a+outer0+lift0,b+outer1+lift1,b+outer1-Vector3.UP*0.05,a+outer0-Vector3.UP*0.05,Color("74665f"))
		if d%10==0 and not country:
			# Drain grate is flush with the sidewalk; all slot geometry is batched.
			var drain := a + Vector3(side*3.85,0.155,-0.85)
			m.box(drain,Vector3(0.38,0.025,0.77),Color("48434a",0.85))
			for j in 6:
				m.box(drain+Vector3(0,0.015,-0.29+j*0.115),Vector3(0.31,0.012,0.035),Color("211f25"))
		var x := Vector3.RIGHT*side
		var low := Vector3.DOWN*0.05
		terrain.face(a+outer0+low,a+x*82+low,b+x*82+low,b+outer1+low,Color(0.4,0.55,0.24,0.5))


func _understory(near_trees: RefCounted, far_trees: RefCounted, a: Vector3, x: Vector3, d: int, variant: int) -> void:
	# Independent placement keeps the stage 04 forest and markers in place.
	var seed_value := posmod(hash(Vector3i(variant,d,int(x.x))),1000)
	var f := seed_value*0.001
	var h := 9.0+11.0*f
	var at := a+x*(34.0+f*12.0)-Vector3.UP*0.12
	at.y=_verge_height(absf(at.x),-at.z,variant,int(x.x))-0.12
	var axis := Vector3.RIGHT*(h*0.29)
	var tint := Color("859d9d")
	_foliage(near_trees,at,h,axis,f>0.5,tint)
	_foliage(far_trees,at,h,axis,f>0.5,tint)
	if f<0.34:
		return
	for k in 3:
		var p := a+x*(7.45+f*4.2+k*0.73)-Vector3.FORWARD*k
		p.y=_verge_height(absf(p.x),-p.z,variant,int(x.x))-0.04
		var small := 0.8+f*(1.3+k*0.41)
		var needles := Color("beb449") if seed_value%5==1 else Color("8b9968")
		_foliage(near_trees,p,small,Vector3.RIGHT*small*0.39,false,needles)
		_foliage(near_trees,p,small,Vector3.BACK*small*0.39,false,needles)


func _pole(m: RefCounted, a: Vector3) -> void:
	var p := a+Vector3.LEFT*8.25
	m.box(p+Vector3.UP*3.35,Vector3(0.19,6.7,0.19),Color("534334"))
	m.box(p+Vector3.UP*6.3,Vector3(2.7,0.14,0.15),Color("554232"))
	for dx in [-1,1]:
		var v := p+Vector3(dx,6.46,0)
		var end := v+Vector3.FORWARD*50
		var mid := v.lerp(end,0.5)-Vector3.UP*0.86
		m.beam(v,mid,0.031,0.031,Color("262327"))
		m.beam(mid,end,0.031,0.031,Color("262327"))


func _verge_height(x: float, d: float, variant: int, side: int) -> float:
	# The safety shoulder is always at the road. The larger terrain features
	# fade into identical endpoints; forest placement uses the same surface.
	var fade := smoothstep(0.0,9.0,minf(d,Profile.SPAN-d))
	var scenic_fade := smoothstep(0.0,22.0,minf(d,Profile.SPAN-d))
	var shoulder := smoothstep(5.6,11.0,x)
	var broad := 0.18*sin(x*0.68+d*0.15+variant+side)+0.21*cos(x*0.22-d*0.11)+0.08*sin(x*1.6+d*0.62)
	var base := -0.05+shoulder*fade*broad
	var relief := 0.0
	if variant in [1,4]:
		var fall := 1.0 if variant==1 or side<0 else -1.0
		relief=fall*(2.3+1.8*sin(d*0.041+x*0.086))*smoothstep(9.0,29.0,x)
	elif variant in [2,5]:
		var cliff := (variant==2 and side<0) or (variant==5 and side>0)
		var rise := (9.0+3.2*sin(d*0.072+x*0.22)+1.4*cos(d*0.14-x*0.16)) if cliff else -(4.4+1.6*sin(d*0.09+x*0.08))
		relief=rise*smoothstep(8.0,19.5 if cliff else 28.0,x)
	# Continuous layered road cuts, faded to identical sector joins.
	if route==Profile.ALPINE and ((variant in [0,6] and side<0) or (variant==2 and side<0) or (variant==5 and side>0)):
		var offset := 0.65*sin(d*0.27+variant)+0.40*sin(d*0.91+side)
		var ledge := smoothstep(10.2+offset,13.7+offset,x)*2.4 + smoothstep(14.6+offset,17.1+offset,x)*1.2
		var strata := 0.37*sin(d*0.65+x*0.83)+0.23*sin(d*1.39-x*1.71)
		var root := smoothstep(9.7,12.2,x)*(1.0-smoothstep(23.0,34.0,x))
		relief += (ledge+strata*root)*(1.0-smoothstep(22.0,40.0,x))
	if route==Profile.ALPINE:
		# Elevated irregular wooded foothills outside the guardrail. The
		# same sampler is used for every rooted prop, and ends stay flat.
		var foothill := smoothstep(18.0,46.0,x)
		var folds := 0.60*sin(x*0.83+d*0.11+side)+0.46*cos(d*0.35-x*0.41+variant)
		var rolling := 2.6+2.2*sin(d*0.044+x*0.113+variant*1.5)+1.1*cos(x*0.28-d*0.069)
		relief += foothill*(rolling+folds)
	return base+scenic_fade*relief

func _grass(terrain: RefCounted, a: Vector3, x: Vector3, variant: int) -> void:
	for k in 17:
		var p := a+x*rng.randf_range(6.25,14.0)+Vector3.FORWARD*rng.randf_range(0,4)
		p.y=_verge_height(absf(p.x),-p.z,variant,int(x.x))-0.025
		var patch := 0.5+0.5*sin(p.z*0.67+p.x*1.21+variant)
		var h := rng.randf_range(0.08,0.22)*(0.66+1.75*patch*patch)
		var green := Color("455b2e").lerp(Color("a3a36d"),rng.randf()*patch)
		for blade in 4:
			var foot := p+Vector3.RIGHT*(blade-1.5)*h*0.3
			var tip := foot+Vector3((blade-1.5)*0.28,rng.randf_range(0.6,1.2),rng.randf_range(-0.4,0.4))*h
			terrain.face(foot,foot+Vector3.RIGHT*h*0.113,tip,tip,green)


func _strip(m: RefCounted, a: Vector3, b: Vector3, x: float, width: float, c: Color, y := 0.014, variant := 0) -> void:
	# Split at asphalt cross-section columns. Lift the painted ribbon a few
	# millimetres above the matching triangles; shoulder ends retain zero.
	var left := x-width*0.5
	var right := x+width*0.5
	var cuts := PackedFloat32Array([left])
	for j in Surface.COLUMNS+1:
		var cut := Surface.column_x(route,j)
		if cut>left and cut<right: cuts.append(cut)
	cuts.append(right)
	for j in cuts.size()-1:
		var l := cuts[j]
		var r := cuts[j+1]
		var al := Vector3(l,y+Surface.local_offset(route,variant,-a.z,l),0)
		var ar := Vector3(r,y+Surface.local_offset(route,variant,-a.z,r),0)
		var bl := Vector3(l,y+Surface.local_offset(route,variant,-b.z,l),0)
		var br := Vector3(r,y+Surface.local_offset(route,variant,-b.z,r),0)
		m.face(a+al,a+ar,b+br,b+bl,c)


func _boulder(m: RefCounted, p: Vector3, scale_m: float) -> void:
	RockScan.append(m,p-Vector3.UP*0.22,scale_m,scale_m*rng.randf_range(0.78,1.25),hash(p),Color(0.4,0.36,0.31,0.05))


func _pine(m: RefCounted, far: RefCounted, p: Vector3, h: float, amber: bool) -> void:
	if route==Profile.ALPINE: _register_root(p,1.25+h*0.16)
	var tint := Color(0.67,0.89,0.82) if not amber else Color(1.0,0.61,0.22)
	var width := h*rng.randf_range(0.185,0.265)
	var first := rng.randf()<0.5
	var tilt := rng.randf_range(-0.38,0.38)
	var axis := Vector3.RIGHT.rotated(Vector3.UP,tilt)*width
	if absf(p.x)<21.0:
		Conifer.grow(m,p,h,route==Profile.WINTER,hash(p))
	else:
		_foliage(m,p,h,axis,first,tint)
		_foliage(m,p,h,axis.rotated(Vector3.UP,PI*0.5),first,tint)
	_foliage(far,p,h,axis,first,tint)


func _foliage(m: RefCounted, p: Vector3, h: float, axis: Vector3, first: bool, tint: Color) -> void:
	var u := 0.002 if first else 0.502
	m.face(p-axis,p+axis,p+axis+Vector3.UP*h,p-axis+Vector3.UP*h,tint)
	m.uvs.append_array([Vector2(u,1),Vector2(u+0.496,1),Vector2(u+0.496,0),Vector2(u,0)])
