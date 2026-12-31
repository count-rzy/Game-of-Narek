extends Node3D
## Temporary original model. Local -Z is forward. Units are metres.
const MeshBatch = preload("mesh_builder.gd")
const ENAMEL := Color("ba582c")
const RUST := Color("7b3824")
const TRIM := Color("bdb7a5")
const TYRE := Color("17181a")
const BLACK := Color("222124")
const GLASS := Color("273c49")
var shell := Node3D.new()
var wheels: Array[Node3D] = []
var brake := ShaderMaterial.new()
var chrome := ShaderMaterial.new()
var rust := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var wear := Vector2(-1,-1)
var spin := 0.0


func _ready() -> void:
	add_child(shell)
	var paint := MeshBatch.new()
	var detail := MeshBatch.new()
	var windows := MeshBatch.new()
	var lights := MeshBatch.new()
	# Successive cross sections form the hood, beltline, shoulders and tail.
	var last := PackedVector3Array()
	for section in [[-2.28,0.85,0.76],[-2.12,0.93,0.84],[-1.46,0.96,0.88],[-0.91,0.94,0.91],[0.25,0.94,0.92],[1.22,0.975,0.975],[2.06,0.94,0.94],[2.18,0.91,0.89]]:
		var z: float = section[0]
		var w: float = section[1]
		var h: float = section[2]
		var sill := 0.36 if z>1.9 else 0.25
		var ring := PackedVector3Array([Vector3(-w+0.09,sill,z),Vector3(w-0.09,sill,z),
			Vector3(w,0.47,z),Vector3(w,h-0.09,z),Vector3(w-0.055,h,z),Vector3(w-0.16,h+0.012,z),
			Vector3(0,h+0.024,z),Vector3(-w+0.16,h+0.012,z),Vector3(-w+0.055,h,z),Vector3(-w,h-0.09,z),Vector3(-w,0.47,z)])
		if not last.is_empty():
			for k in ring.size():
				var j := (k+1)%ring.size()
				paint.face(last[k],last[j],ring[j],ring[k],RUST if k==0 else ENAMEL)
		last = ring
	paint.box(Vector3(0,0.625,2.15),Vector3(1.8,0.52,0.064),ENAMEL)
	paint.box(Vector3(0,0.54,-2.22),Vector3(1.68,0.44,0.12),ENAMEL)
	# Fastback pillars and sloping glass.
	var roof := [Vector3(-0.68,1.385,-0.36),Vector3(-0.70,1.395,0.63),Vector3(0.70,1.395,0.63),Vector3(0.68,1.385,-0.36)]
	paint.face(roof[0],roof[1],roof[2],roof[3],ENAMEL)
	windows.face(Vector3(-0.78,0.925,1.595),Vector3(0.78,0.925,1.595),roof[2],roof[1],GLASS)
	windows.face(Vector3(0.82,0.90,-1.04),Vector3(-0.82,0.90,-1.04),roof[0],roof[3],GLASS)
	for i in range(1,8):
		var t := i/9.0
		var p := Vector3(0.70,1.40,0.64).lerp(Vector3(0.78,0.945,1.61),t)
		detail.box(Vector3(0,p.y,p.z),Vector3(p.x*2,0.003,0.004),Color("3d484a"))
	for s in [-1.0,1.0]:
		var top := Vector3(0.70*s,1.395,0.63)
		var front := Vector3(0.68*s,1.385,-0.36)
		var c := Vector3(0.84*s,0.935,1.22)
		var a := Vector3(0.82*s,0.91,-1.04)
		var tail := Vector3(0.78*s,0.952,1.60)
		windows.face(a,front,top,c,GLASS)
		paint.face(top,tail,c,top,ENAMEL)
		paint.beam(c,top,0.09,0.08,ENAMEL)
		paint.beam(tail,top,0.125,0.065,ENAMEL)
		paint.beam(a,front,0.065,0.065,ENAMEL)
		detail.beam(a,c,0.031,0.03,TRIM)
		detail.beam(front,top,0.036,0.031,TRIM)
		detail.beam(Vector3(0.833*s,0.931,0.38),Vector3(0.705*s,1.39,0.36),0.047,0.045,BLACK)
		detail.beam(Vector3(0.643*s,1.40,0.632),Vector3(0.711*s,0.974,1.546),0.025,0.028,TRIM)
		detail.box(Vector3(0.96*s,0.56,0),Vector3(0.02,0.025,4.07),BLACK)
		detail.box(Vector3(0.95*s,0.772,0.28),Vector3(0.031,0.038,0.19),TRIM)
		detail.beam(Vector3(0.84*s,0.938,-0.7),Vector3(1.022*s,1.0,-0.7),0.06,0.04,BLACK)
		paint.box(Vector3(1.065*s,1.02,-0.71),Vector3(0.2,0.115,0.125),ENAMEL)
		detail.box(Vector3(1.065*s,1.02,-0.64),Vector3(0.164,0.088,0.01),GLASS)
		for z in [-1.39,1.54]:
			var centre := Vector3(0.877*s,0.345,z)
			_make_wheel(centre,s)
			for i in 16:
				var u := Vector3(0.119*s,0,0)
				var p := Vector3(0,0,0.394)
				detail.beam(centre+u+p.rotated(Vector3.LEFT,PI*i/16),centre+u+p.rotated(Vector3.LEFT,PI*(i+1)/16),0.048,0.045,BLACK)
	# Recessed light panel with chrome rings and brake lamps.
	detail.box(Vector3(0,0.69,2.19),Vector3(1.766,0.30,0.045),BLACK)
	detail.box(Vector3(0,0.864,2.187),Vector3(1.79,0.018,0.04),TRIM)
	detail.box(Vector3(0,0.455,2.228),Vector3(1.91,0.115,0.135),TRIM)
	detail.box(Vector3(0,0.45,2.30),Vector3(1.88,0.049,0.03),BLACK)
	detail.box(Vector3(0,0.695,2.222),Vector3(0.465,0.154,0.022),Color("ffeabe"))
	for s in [-1.0,1.0]:
		for x in [0.485,0.735]:
			var lamp := Vector3(s*x,0.69,2.215)
			detail.cylinder(lamp,Vector3.BACK,0.046,0.112,0.112,TRIM,24)
			lights.cylinder(lamp+Vector3.BACK*0.031,Vector3.BACK,0.03,0.099,0.091,Color("e11c12"),24)
			detail.cylinder(lamp+Vector3.BACK*0.047,Vector3.BACK,0.005,0.056,0.056,Color("731910"),20)
		detail.box(Vector3(s*0.63,0.45,2.298),Vector3(0.075,0.18,0.062),BLACK)
		detail.box(Vector3(s*0.84,0.45,2.13),Vector3(0.21,0.102,0.21),TRIM)
		detail.box(Vector3(s*0.647,0.63,-2.29),Vector3(0.34,0.115,0.055),Color("fff3c9"))
	detail.box(Vector3(0,0.63,-2.29),Vector3(0.92,0.14,0.04),BLACK)
	detail.box(Vector3(0,0.306,1.72),Vector3(1.55,0.19,0.65),TYRE)
	detail.cylinder(Vector3(-0.62,0.322,2.15),Vector3.BACK,0.33,0.067,0.067,TRIM,16)
	detail.cylinder(Vector3(-0.62,0.322,2.32),Vector3.BACK,0.01,0.053,0.053,BLACK,16)
	detail.beam(Vector3(-0.855,0.942,1.78),Vector3(-0.856,1.599,1.985),0.012,0.012,BLACK)
	glass.shader = preload("glass.gdshader")
	glass.set_shader_parameter("pines",preload("terrain/conifers.png"))
	rust.shader = preload("rust.gdshader")
	chrome.shader = preload("trim.gdshader")
	brake.shader = chrome.shader
	brake.set_shader_parameter("lamps",true)
	paint.bake(shell,"Weathered steel",rust)
	detail.bake(shell,"Chrome and trim",chrome)
	windows.bake(shell,"Glass",glass)
	lights.bake(shell,"Rear lights",brake)
	var plate := Label3D.new()
	plate.text = "N A R E K"
	plate.font_size = 64
	plate.outline_size = 1
	plate.pixel_size = 0.00128
	plate.modulate = Color("10141b")
	plate.position = Vector3(0,0.695,2.236)
	shell.add_child(plate)
	var shade := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.76,5.5)
	shade.mesh = plane
	shade.position.y = 0.019
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var soft := ShaderMaterial.new()
	soft.shader = Shader.new()
	soft.shader.code = """shader_type spatial;
	render_mode unshaded, fog_disabled;
	void fragment() {
		vec2 v = abs(UV-0.5)*2.0;
		ALBEDO = vec3(0.009,0.004,0.013);
		ALPHA = 0.86*(1.0-smoothstep(0.55,1.0,length(v*v)));
	}"""
	shade.material_override = soft
	add_child(shade)


func _make_wheel(centre: Vector3, s: float) -> void:
	var wheel := Node3D.new()
	add_child(wheel)
	wheels.append(wheel)
	wheel.position = centre
	var mesh := MeshBatch.new()
	var ax := Vector3.RIGHT*s
	mesh.cylinder(Vector3.ZERO,ax,0.264,0.34,0.34,TYRE,24)
	mesh.cylinder(ax*0.135,ax,0.024,0.235,0.214,Color("aba491"),24)
	mesh.cylinder(ax*0.15,ax,0.01,0.18,0.18,BLACK,24)
	for k in 6:
		var v := Vector3.UP.rotated(ax,k*TAU/6.0)
		mesh.beam(ax*0.159+v*0.045,ax*0.159+v*0.19,0.025,0.045,TRIM)
	mesh.cylinder(ax*0.16,ax,0.035,0.075,0.068,Color("80624a"))
	mesh.bake(wheel,"Wheel",MeshBatch.paint(0.65,0.16))


func pose(travel: float, wheel_angle: float, roll: float, pitch: float, stopping: bool) -> void:
	spin = fmod(spin-travel/0.34,TAU)
	for w in wheels:
		w.rotation = Vector3(spin, -wheel_angle if w.position.z<0 else 0.0, 0.0)
	shell.rotation.z = roll
	shell.rotation.x = pitch
	brake.set_shader_parameter("braking",1.0 if stopping else 0.0)


func damage(left: int, right: int) -> void:
	var level := Vector2(minf(1.0,sqrt(left/80.0)),minf(1.0,sqrt(right/80.0)))
	if level!=wear:
		wear = level
		for material in [chrome,brake,rust]:
			material.set_shader_parameter("wear",wear)
