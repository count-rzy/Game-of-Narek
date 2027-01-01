extends RefCounted
## Bounded near-field volumetric conifers; distant silhouettes keep atlas LOD.
## Meshes are baked into the existing tree batch, not separate scene nodes.
static func _face(m: RefCounted,a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	m.face(a,b,c,d,tint)
	m.uvs.append_array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])

static func grow(m: RefCounted,p: Vector3,h: float,winter: bool,seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	var phase := rng.randf()*TAU
	var trunk := Color("584c3d",0.08)
	var rings: Array = []
	for tier in 3:
		var row := PackedVector3Array()
		for j in 9:
			var angle := TAU*j/8
			var r := h*0.019*(1.0-tier*0.43)
			row.append(p+Vector3(cos(angle)*r,tier*h*0.44,sin(angle)*r))
		rings.append(row)
	for tier in 2:
		for j in 8: _face(m,rings[tier][j],rings[tier][j+1],rings[tier+1][j+1],rings[tier+1][j],trunk)
	# Real radial boughs with alpha-cut needles, never full-tree cross cards.
	var tone := Color("b6c4b2",0.16)
	for tier in 12:
		var t := float(tier)/12
		var y := h*(0.12+t*0.87)
		var radius := h*0.28*pow(1.0-t,0.85)
		for j in 8:
			var angle := TAU*j/8+phase+tier*2.4+rng.randf_range(-0.18,0.18)
			var radial := Vector3(cos(angle),0,sin(angle))
			var across := Vector3.UP.cross(radial)
			var reach := radius*rng.randf_range(0.70,1.10)
			var root := p+Vector3.UP*(y+rng.randf_range(-0.035,0.035)*h)
			var tip := root+radial*reach-Vector3.UP*reach*0.14
			var width := reach*0.39
			# Two warped surfaces per branch: forked sprays have depth at eye level.
			for tilt in 2:
				var cross_axis := across if tilt==0 else (across*0.42+Vector3.UP*0.73)
				var center := root.lerp(tip,0.48)+Vector3.UP*reach*0.10
				var rows := [root-radial*reach*0.08,center,tip]
				for segment in 2:
					var a: Vector3=rows[segment]
					var b: Vector3=rows[segment+1]
					m.face(a-cross_axis*width,a+cross_axis*width,b+cross_axis*width,b-cross_axis*width,tone)
					var v0 := 1.0-segment*0.5
					var v1 := 1.0-(segment+1)*0.5
					m.uvs.append_array([Vector2(0,v0),Vector2(1,v0),Vector2(1,v1),Vector2(0,v1)])
