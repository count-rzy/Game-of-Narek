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


static func knot(i: int, channel: int, track := ALPINE) -> float:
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
