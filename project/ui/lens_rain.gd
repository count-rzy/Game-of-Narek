extends Control
## Low uses only alpha and vector highlights. Full refracts through at
## most 24 tiny patches, with one shared screen copy before the HUD.
const COUNTS := [0,12,24]
var refraction := ShaderMaterial.new()
var corners := PackedVector2Array([Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)])
var coords := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
var tint := PackedColorArray([Color.WHITE])
var previous := 0.0
var amount := 0.0
var clock := 0.0
var wind := 0.0
var quality := 1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	refraction.shader=preload("droplet.gdshader")
	hide()

func present(wetness: float,seconds: float,speed: float,level: int) -> void:
	amount=clampf(wetness,0.0,1.0)
	wind=clampf(speed/42.0,0.0,1.0)
	# Integrate the flow. Scaling the absolute clock by speed would make
	# the drops jump across the frame when braking late in a long drive.
	if seconds<previous: clock=0.0
	clock+=maxf(0.0,seconds-previous)*(1.0+0.48*wind)
	previous=seconds
	quality=clampi(level,0,2)
	visible=amount>0.004 and quality>0
	var optics := refraction if visible and quality==2 else null
	if material!=optics: material=optics
	if visible: queue_redraw()

func _fraction(i: int,salt: int) -> float:
	return float(posmod(hash(Vector2i(i+107,salt)),65521))/65520.0

func _draw() -> void:
	if quality==0 or amount<=0.004: return
	var viewport_scale:=minf(size.x/1280.0,size.y/720.0)
	for i in COUNTS[quality]:
		var seed:=_fraction(i,77)
		var drift:=_fraction(i,535)
		var rate:=lerpf(0.11,0.27,seed)
		var phase:=fposmod(clock*rate+_fraction(i,217),1.0)
		var alpha:=amount*smoothstep(0.025,0.14,phase)*(1.0-smoothstep(0.77,1.0,phase))
		# Offset birth thresholds to make rain intensity naturally alter the
		# number of visible droplets without a hard quality-dependent flicker.
		alpha*=smoothstep(seed*0.72,seed*0.72+0.22,amount)
		if alpha<0.008: continue
		var side: float=-1.0 if i%2==0 else 1.0
		var x:=0.5+side*(0.22+0.245*_fraction(i,93)+phase*0.04*wind)
		var y:=_fraction(i,612)*0.87+phase*(0.17+0.23*drift)-0.13
		var pos:=Vector2(x*size.x,y*size.y)
		var radius: float=(5.5+8.8*drift)*maxf(0.70,viewport_scale)
		var stretch:=1.15+phase*0.84+wind*0.28
		if quality==2:
			tint[0]=Color(1,1,1,alpha)
			draw_set_transform(pos,side*0.12*wind,Vector2(radius,radius*stretch))
			draw_primitive(corners,tint,coords)
			draw_set_transform(Vector2.ZERO)
			continue
		# Dark water body, a clear rim and asymmetrical optical highlights.
		# All shapes are alpha blended; they never intercept controls.
		if phase>0.32:
			draw_line(pos-Vector2(side*radius*0.22,radius*(2.0+phase*1.6)),pos-Vector2(0,radius*0.6),Color(0.62,0.77,0.83,alpha*0.085),maxf(1.0,radius*0.22),true)
		draw_set_transform(pos,side*0.12*wind,Vector2(radius,radius*stretch))
		draw_circle(Vector2.ZERO,1.0,Color(0.035,0.065,0.090,alpha*0.24),true,-1.0,true)
		draw_arc(Vector2.ZERO,0.91,0.23,PI*1.51,18,Color(0.56,0.78,0.92,alpha*0.35),0.11,true)
		draw_arc(Vector2(-0.025,0.035),0.73,PI*1.02,PI*1.56,12,Color(0.96,0.98,1.0,alpha*0.46),0.12,true)
		draw_circle(Vector2(-0.24,-0.41),0.15,Color(0.92,0.97,1.0,alpha*0.40),true,-1.0,true)
		draw_set_transform(Vector2.ZERO)
