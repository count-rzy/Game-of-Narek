extends RefCounted
## One uniform cubic B-spline span per sector. Both the car and the vertex
## shaders sample the same two polynomials in normalized local coordinates.
const SPAN := 100
const WIDTH := 5.25
const EDGE := 5.68
const STEP := 2
enum { ALPINE, WINTER, JAPAN }
const NAMES := ["Горный перевал", "Снежный пик", "Япония"]
var route: int
var width := WIDTH
var edge := EDGE
var lane := 2.45
var index := -1000000
var bend := Vector4.ZERO
var rise := Vector4.ZERO


func _init(track := ALPINE) -> void:
	route = track
	if route==JAPAN:
		width = 3.45
		edge = 3.53
		lane = 1.72


static func sector(d: float) -> int:
	return floori(d / SPAN)


static func _start_knot(i: int, channel: int, track := ALPINE) -> float:
	if i <= 1:
		return 0.0
	if track!=ALPINE:
		# Rolling climbs in the snow, tighter but gentler bends in the village.
		var seed_value := 1719 + track*151 + channel*23
		var fraction := float(posmod(hash(Vector2i(i,seed_value)),65536))/32767.5 - 1.0
		if track==WINTER:
			if channel==1:
				return sin((i-1)*1.09)*5.0+fraction*1.6
			return -12.0 if i==2 else fraction*14.5
		if channel==1:
			return fraction*0.85
		return 6.0*sin((i-1)*1.9)+fraction*2.9
	if i == 2:
		return 10.0 if channel==0 else 1.9
	if i == 3:
		return -8.0 if channel==0 else -1.3
	# A knot is determined by its index, so skipping or replaying sectors
	# doesn't require keeping any history in memory.
	var n := posmod(hash(Vector2i(i, 1719 + channel * 23)),65536)
	return (float(n)/32767.5 - 1.0) * (12.0 if channel==0 else 2.2)


static func knot(i: int, channel: int, track := ALPINE) -> float:
	# Preserve the launch stretch. Beyond it, bounded, incommensurate waves
	# produce kilometre-scale sweeping bends and sustained grades instead of
	# small random wiggles. No accumulated coordinates or sequential RNG.
	if i<=6:
		return _start_knot(i,channel,track)
	var u := float(i-6)
	var blend := smoothstep(0.0,4.0,u)
	var amp: float
	var target: float
	if channel==0:
		amp = [62.0,56.0,24.0][track]
		var frequency: float = [0.40,0.43,0.60][track]
		var secondary: float = [9.0,11.0,7.0][track]
		var other_freq: float = [0.183,0.221,0.267][track]
		var phase := track*0.75
		target = amp*sin(u*frequency)*(0.92+0.08*sin(u*0.137+phase)) + secondary*(sin(u*other_freq+phase)-sin(phase)*0.35)
	else:
		amp = [12.5,15.0,6.5][track]
		var frequency: float = [0.49,0.46,0.56][track]
		var phase := float(track)*0.64
		target = amp*sin(u*frequency+phase)+3.3*sin(u*0.227-phase)
	return lerpf(_start_knot(6,channel,track),target,blend)


static func curvature(v: Vector4, t: float) -> float:
	# Geometric road curvature in the horizontal plane, in inverse metres.
	var tangent := slope(v,t)
	return (2.0*v.z+6.0*v.w*t)/(SPAN*SPAN*pow(1.0+tangent*tangent,1.5))


static func coefficients(i: int, channel: int, track := ALPINE) -> Vector4:
	var a := knot(i-1,channel,track)
	var b := knot(i,channel,track)
	var c := knot(i+1,channel,track)
	var d := knot(i+2,channel,track)
	return Vector4((a+4*b+c)/6.0,(c-a)/2.0,(a-2*b+c)/2.0,(-a+3*b-3*c+d)/6.0)


static func sample(v: Vector4, t: float) -> float:
	return v.x+t*(v.y+t*(v.z+t*v.w))


static func slope(v: Vector4, t: float) -> float:
	return (v.y+t*(2.0*v.z+t*3.0*v.w))/SPAN


static func extrema(v: Vector4,t0: float,t1: float) -> Vector2:
	# Exact cubic extrema for mesh culling, including vertices that extend
	# a few metres beyond a cached span (trees/roof edges/beam ends).
	var p0 := sample(v,t0)
	var p1 := sample(v,t1)
	var limits := Vector2(minf(p0,p1),maxf(p0,p1))
	var a := 3.0*v.w
	var b := 2.0*v.z
	var c := v.y
	var roots: Array[float] = []
	if absf(a)<0.000001:
		if absf(b)>0.000001: roots.append(-c/b)
	else:
		var disc := b*b-4.0*a*c
		if disc>=0.0:
			roots.append((-b-sqrt(disc))/(2.0*a))
			roots.append((-b+sqrt(disc))/(2.0*a))
	for t in roots:
		if t>t0 and t<t1:
			var p := sample(v,t)
			limits.x=minf(limits.x,p)
			limits.y=maxf(limits.y,p)
	return limits


func locate(d: float) -> float:
	var i := sector(d)
	if i != index:
		index = i
		bend = coefficients(i,0,route)
		rise = coefficients(i,1,route)
	return (d - i * SPAN)/SPAN


func centre(d: float) -> float:
	var t := locate(d)
	return sample(bend,t)


func height_at(d: float) -> float:
	# Interpolate the actual asphalt triangles to keep tyres on the ground.
	var t := locate(d)
	var u := floorf(t*SPAN/STEP)*STEP/SPAN
	return lerpf(sample(rise,u),sample(rise,u+float(STEP)/SPAN),(t-u)*SPAN/STEP)
