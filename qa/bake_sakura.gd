extends SceneTree
## Rebuild the two blossom sprays with godot --headless --path project --script ../qa/bake_sakura.gd
const SIZE := 512
var atlas := Image.create(SIZE*2,SIZE,false,Image.FORMAT_RGBA8)
var rng := RandomNumberGenerator.new()
var left := 0


func dab(p: Vector2, radius: float, color: Color) -> void:
	var x := roundi(p.x)
	var y := roundi(p.y)
	var r := ceili(radius)
	if x<r+3 or x>=SIZE-r-3 or y<r+3 or y>=SIZE-r-3:
		return
	for j in range(-r,r+1):
		var w := roundi(sqrt(maxf(0,radius*radius-j*j)))
		if w>0:
			atlas.fill_rect(Rect2i(left+x-w,y+j,w*2+1,1),color)


func twig(a: Vector2, b: Vector2, width: float) -> void:
	var steps := ceili(a.distance_to(b))
	for i in steps:
		var t := float(i)/steps
		var p := a.lerp(b,t)
		p.y += sin(t*PI)*width*1.6
		dab(p,maxf(1.0,width*(1.0-0.6*t)),Color("502a36"))


func spray(p: Vector2, shade: float) -> void:
	for j in 8:
		var angle := rng.randf()*TAU
		var b := p+Vector2.from_angle(angle)*rng.randf_range(5,36)
		var tone := clampf(shade-(b.y-p.y)*0.01+rng.randf_range(-0.25,0.17),0.0,1.0)
		twig(p,b,1.2)
		for k in 21:
			var petal := b+Vector2(rng.randfn(0,9),rng.randfn(0,7))
			var value := clampf(tone+rng.randf_range(-0.21,0.23),0.0,1.0)
			var base := Color("893557").lerp(Color("ff91af"),minf(1.0,value*2.2))
			var color := base.lerp(Color("fff5ed"),smoothstep(0.4,1.0,value))
			var r := rng.randf_range(1.7,5.1)
			dab(petal,r,color)
			dab(petal+Vector2(r*0.65,-r*0.73),r*0.62,color.lightened(0.23))


func _initialize() -> void:
	rng.seed = 457310
	for n in 2:
		left = n*SIZE
		for j in 21:
			var a := j*2.4
			var start := Vector2(256,298)
			var offset := Vector2(cos(a),sin(a)*0.86)*rng.randf_range(111,186)
			var end := Vector2(256,244)+offset
			var fork := start.lerp(end,0.5)+Vector2(rng.randfn(0,24),rng.randfn(0,14))
			twig(start,fork,3.0)
			twig(fork,end,2.0)
			for k in 7:
				var p := fork.lerp(end,rng.randf_range(-0.26,1.0))+Vector2(rng.randfn(0,15),rng.randfn(0,16))
				spray(p,0.32+j*0.017+(256.0-p.y)*0.0018)
	atlas.fix_alpha_edges()
	quit(atlas.save_png("res://art/terrain/sakura.png"))
