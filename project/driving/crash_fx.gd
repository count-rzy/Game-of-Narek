extends Node3D
## Small fixed particle pool: no per-crash nodes or GPU compute requirement.
const SPARKS := 25
const DUST := 18
var sparks := MultiMeshInstance3D.new()
var dust := MultiMeshInstance3D.new()
var spark_velocity: Array[Vector3] = []
var dust_velocity: Array[Vector3] = []
var spark_life: Array[float] = []
var dust_life: Array[float] = []
var source := Vector3.ZERO


func _ready() -> void:
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.vertex_color_use_as_albedo = true
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.025,0.025,0.19)
	spark_mesh.material = spark_mat
	sparks.multimesh = _pool(spark_mesh,SPARKS)
	add_child(sparks)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	dust_mat.vertex_color_use_as_albedo = true
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1,1,1),Color(1,1,1,0.5),Color(1,1,1,0)])
	gradient.offsets = PackedFloat32Array([0.0,0.47,1.0])
	var texture := GradientTexture2D.new()
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5,0.5)
	texture.fill_to = Vector2(1.0,0.5)
	texture.gradient = gradient
	dust_mat.albedo_texture = texture
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE
	puff.material = dust_mat
	dust.multimesh = _pool(puff,DUST)
	add_child(dust)
	hide()


func _pool(mesh: Mesh, count: int) -> MultiMesh:
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_colors = true
	pool.mesh = mesh
	pool.instance_count = count
	pool.visible_instance_count = count
	return pool


func begin(pos: Vector3, side: float, wall: bool) -> void:
	source = pos
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231 + int(side*100) + int(wall)
	spark_velocity.clear()
	dust_velocity.clear()
	spark_life.clear()
	dust_life.clear()
	for i in SPARKS:
		spark_velocity.append(Vector3(-side*rng.randf_range(0.8,4.2)+rng.randf_range(-1.8,1.8),rng.randf_range(0.5,2.8),rng.randf_range(-2.6,4.4)))
		spark_life.append(rng.randf_range(0.20,0.58))
	for i in DUST:
		dust_velocity.append(Vector3(rng.randf_range(-0.6,0.6)-side*rng.randf_range(0.1,1.0),rng.randf_range(0.1,0.5),rng.randf_range(-1.3,1.6)))
		dust_life.append(rng.randf_range(0.72,1.6))
	show()


func sample(time: float, view: Vector3) -> void:
	for i in SPARKS:
		var alive := clampf(1.0-time/spark_life[i],0.0,1.0)
		var offset := spark_velocity[i]*time+Vector3.DOWN*4.8*time*time
		var spot := source+offset
		spot.y=maxf(source.y-0.25,spot.y)
		var velocity := spark_velocity[i]+Vector3.DOWN*9.6*time
		var basis := Basis.looking_at(velocity.normalized() if velocity.length()>0.001 else Vector3.FORWARD,Vector3.UP)
		sparks.multimesh.set_instance_transform(i,Transform3D(basis.scaled(Vector3.ONE*alive*1.4),spot))
		sparks.multimesh.set_instance_color(i,Color(1.0,0.48+0.4*alive,0.10+0.32*alive,1))
	for i in DUST:
		var age := time-float(i%5)*0.045
		var phase := clampf(age/dust_life[i],0.0,1.0)
		var opacity := sin(PI*phase)*0.22 if age>=0.0 else 0.0
		var spot := source+Vector3(0,0.03,0)+dust_velocity[i]*maxf(age,0)
		var aim := view-spot
		var basis := Basis.looking_at(aim.normalized() if aim.length()>0.001 else Vector3.BACK,Vector3.UP)
		var scale := (0.35+1.8*phase) if opacity>0.0 else 0.0
		dust.multimesh.set_instance_transform(i,Transform3D(basis.scaled(Vector3.ONE*scale),spot))
		dust.multimesh.set_instance_color(i,Color(0.47,0.40,0.31,opacity))
