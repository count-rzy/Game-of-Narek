extends RefCounted
## Distance-seeded forecast, time-domain water uptake/evaporation. Same route
## and fixed simulation steps yield identical state, regardless of graphics.
const Profile = preload("../world/profile.gd")
const MAX_WET_GRIP_LOSS := 0.075
const MAX_WET_BRAKE_LOSS := 0.085
var route: int
var clock := 0.0
var cloud := 0.0
var rain := 0.0
var road_wetness := 0.0
var body_wetness := 0.0
var lens_wetness := 0.0

func _init(track := Profile.ALPINE) -> void:
	route=track

static func forecast(track: int,distance: float) -> Vector2:
	# All weather blocks begin and finish clear, avoiding a discontinuity
	# when the deterministic period wraps. Different routes use their own
	# lengths/intensity; winter retains its existing snowfall throughout.
	var length: float=[1900.0,2100.0,1650.0][track]
	var block:=floori(maxf(distance,0.0)/length)
	var d:=fposmod(maxf(distance,0.0),length)/length
	var intensity:=0.76+0.24*float(posmod(hash(Vector2i(block+17,track+490)),997))/996.0
	var cover:=smoothstep(0.065,0.18,d)*(1.0-smoothstep(0.65,0.86,d))
	if track==Profile.WINTER:
		return Vector2(cover*0.56*intensity,0.0)
	var shower:=smoothstep(0.18,0.30,d)*(1.0-smoothstep(0.51,0.66,d))*intensity
	return Vector2(cover*(0.76+intensity*0.24),shower)

static func relax(value: float,target: float,dt: float,seconds: float) -> float:
	var next:=lerpf(value,target,1.0-exp(-dt/maxf(0.05,seconds)))
	if target==0.0 and next<0.0001: return 0.0
	return clampf(next,0.0,1.0)

func advance(dt: float,distance: float,speed: float) -> void:
	if dt<=0.0: return
	clock+=dt
	var goal:=forecast(route,distance)
	cloud=relax(cloud,goal.x,dt,3.5)
	rain=relax(rain,goal.y,dt,2.4)
	var wind:=clampf(speed/45.0,0.0,1.0)
	var road_target:=cloud*0.14 if route==Profile.WINTER else rain
	var body_target:=cloud*0.08 if route==Profile.WINTER else rain
	road_wetness=relax(road_wetness,road_target,dt,5.8 if road_target>road_wetness else 23.0)
	body_wetness=relax(body_wetness,body_target,dt,3.4 if body_target>body_wetness else 13.5-4.5*wind)
	lens_wetness=relax(lens_wetness,rain,dt,0.85 if rain>lens_wetness else 3.6-1.4*wind)

func grip_scale() -> float:
	return 1.0-road_wetness*(0.035 if route==Profile.WINTER else MAX_WET_GRIP_LOSS)

func brake_scale() -> float:
	return 1.0-road_wetness*(0.040 if route==Profile.WINTER else MAX_WET_BRAKE_LOSS)

func label() -> String:
	if route==Profile.WINTER: return "Снег"
	if rain>0.075: return "Дождь"
	if cloud>0.36: return "Пасмурно"
	if road_wetness>0.13: return "Дорога сырая"
	return "Ясно"
