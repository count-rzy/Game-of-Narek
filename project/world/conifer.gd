extends RefCounted
## Natural asymmetric tree, photographic foliage cards + dimensional tapered bark.
## Baked into the existing per-sector batch; no individual tree draw calls.
static func _trunk(m: RefCounted, a: Vector3,b: Vector3,r0: float,r1: float,tint: Color,sides: int,scale_uv: float) -> void:
	var direction := (b-a).normalized()
	var axis := direction.cross(Vector3.FORWARD if absf(direction.z)<0.9 else Vector3.UP).normalized()
	for j in sides:
		var u := float(j)/sides
		var v := float(j+1)/sides
		var x := axis.rotated(direction,TAU*u)
		var y := axis.rotated(direction,TAU*v)
		m.face(a+x*r0,a+y*r0,b+y*r1,b+x*r1,tint)
		m.uvs.append_array([Vector2(u*2,0),Vector2(v*2,0),Vector2(v*2,scale_uv),Vector2(u*2,scale_uv)])

static func grow(m: RefCounted,p: Vector3,h: float,winter: bool,seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	var phase := rng.randf()*TAU
	var species := posmod(seed_value,3)
	var lean_scale := 0.093 if species==1 else 0.045
	var lean := Vector3(rng.randf_range(-lean_scale,lean_scale),0,rng.randf_range(-lean_scale,lean_scale))*h
	var trunk := Color(0.70,0.65,0.58,0.08)
	var prior := p
	var prior_r := h*rng.randf_range(0.015,0.023)
	var crown_start := rng.randf_range(0.11,0.24) if species==0 else rng.randf_range(0.25,0.39)
	var width_factor := rng.randf_range(0.21,0.29) if species==0 else (rng.randf_range(0.14,0.20) if species==1 else rng.randf_range(0.24,0.32))
	for tier in range(1,9):
		var t := tier/8.0
		var next := p+Vector3.UP*h*t+lean*t*t+Vector3(sin(t*5+phase),0,cos(t*4+phase))*h*0.012*t
		var radius := h*0.019*pow(1-t,0.92)+0.006
		_trunk(m,prior,next,prior_r,radius,trunk.darkened(0.26*(1.0-t)),9,prior.distance_to(next)*0.8)
		# Alpha is a material tag; Color.darkened preserves it.
		prior=next
		prior_r=radius
	var tone := Color(0.81,0.92,0.75,0.16).lerp(Color(0.97,0.91,0.72,0.16),float(posmod(seed_value,17))/16.0)
	var tiers := 13
	for tier in tiers:
		var t := float(tier)/tiers
		var hfrac := crown_start+(1-crown_start)*t
		var y := h*hfrac
		var crown := pow(1.0-t,0.84) if species==0 else (pow(1.0-t,1.14) if species==1 else sin(PI*0.12+PI*0.88*t)*pow(1.0-t,0.46))
		var radius := h*width_factor*crown*(0.81+0.22*sin(t*19.0+phase))
		var count := 5 if tier>8 else 7
		for j in count:
			if tier<6 and rng.randf()<0.13: continue
			var angle := TAU*j/count+phase+tier*2.40+rng.randf_range(-0.28,0.28)
			var radial := Vector3(cos(angle),0,sin(angle))
			var across := Vector3.UP.cross(radial)
			var reach := radius*rng.randf_range(0.54,1.28)*(0.81+0.24*cos(angle-phase))
			var root := p+Vector3.UP*(y+rng.randf_range(-0.028,0.028)*h)+lean*hfrac*hfrac
			var droop := 0.12+0.17*(1.0-t) if species!=1 else 0.08
			var mid := root+radial*reach*0.49-Vector3.UP*reach*droop
			var tip := root+radial*reach+Vector3.UP*reach*rng.randf_range(-0.22,0.19)+across*reach*rng.randf_range(-0.19,0.19)
			if tier<7 and j%2==0:
				_trunk(m,root,mid,h*0.0035*(1-t),h*0.0015,trunk,5,reach*0.35)
			var width := reach*rng.randf_range(0.34,0.48)
			for tilt in 2:
				var cross_axis := across if tilt==0 else (across*0.55+Vector3.UP*0.60)
				var points := [root-radial*reach*0.035,mid,tip]
				for segment in 2:
					var a: Vector3=points[segment]
					var b: Vector3=points[segment+1]
					var wa := width*(0.61 if segment==0 else 1.0)
					var wb := width*(1.0 if segment==0 else 0.42)
					m.face(a-cross_axis*wa,a+cross_axis*wa,b+cross_axis*wb,b-cross_axis*wb,tone.darkened((1.0-t)*0.21))
					var v0 := 1.0-segment*0.5
					var v1 := 1.0-(segment+1)*0.5
					m.uvs.append_array([Vector2(0,v0),Vector2(1,v0),Vector2(1,v1),Vector2(0,v1)])
