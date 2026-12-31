extends SceneTree
## Art source for the two evergreen silhouettes. Run manually from the project
## folder with godot --headless --script ../qa/bake_forest.gd.
const W := 512
const H := 1024
var atlas := Image.create(W*2,H,false,Image.FORMAT_RGBA8)
var rng := RandomNumberGenerator.new()
var start := 0


func stroke(a: Vector2, b: Vector2, radius: int, colour: Color) -> void:
	var steps := ceili(a.distance_to(b))
	var delta := (b-a)/maxi(1,steps)
	for k in steps+1:
		var p := a+delta*k
		var x := roundi(p.x)
		var y := roundi(p.y)
		if x<=radius or x>=W-radius or y<radius or y>=H-radius:
			continue
		if radius>0:
			atlas.fill_rect(Rect2i(start+x-radius,y-radius,radius*2+1,radius*2+1),colour)
		else:
			atlas.set_pixel(start+x,y,colour)


func spray(p: Vector2, width: float, side: float, shade: Color) -> void:
	var length := rng.randf_range(0.7,1.3)*width
	var end := p+Vector2(side*rng.randf_range(0.35,0.98),rng.randf_range(0.3,1.1))*length
	stroke(p,end,1,shade)
	for i in 13:
		var t := i/13.0
		var tip := p.lerp(end,t)
		var r := rng.randf_range(0.3,0.78)*width*(1.0-0.5*t)
		var dir := Vector2(rng.randf_range(-1.0,1.0),rng.randf_range(0.38,1.3))
		stroke(tip,tip+dir*r,rng.randi_range(0,1),shade*rng.randf_range(0.76,1.28))


func tree(second: bool) -> void:
	start = W if second else 0
	var trunk := Color("533b27")
	for i in 120:
		stroke(Vector2(256,i*8.55),Vector2(256,(i+1)*8.55),int(1+i*0.084),trunk)
	for layer in 58:
		var h := 1.0-layer/58.0
		var y := 12.0+h*(853.0 if second else 738.0)
		var width := (195 if second else 173)*pow(h,0.71)+9
		var level := rng.randf_range(0.75,1.13)
		for arm in 8:
			if layer<10 and rng.randf()<0.34:
				continue
			var phi := arm*TAU/8+sin(layer*12.94)*2.7
			var side := signf(cos(phi))
			var length := width*level*rng.randf_range(0.56,1.1)
			var spread := length*cos(phi)
			var fall := rng.randf_range(0.12,0.44)*length if second else rng.randf_range(-0.13,0.25)*length
			var tint := Color("426335").lerp(Color("203e31"),rng.randf())
			tint *= (0.84+0.24*cos(phi)+rng.randf_range(-0.12,0.22))*(1.23-0.28*h)
			tint.a = 1.0
			var root := Vector2(256,y+rng.randf_range(-9,9))
			var prev := root
			for j in 24:
				var t := (j+1)/24.0
				var point := root+Vector2(spread*t,fall*t+sin(t*PI)*length*0.119-11.0*t*t*t)
				point.y += rng.randf_range(-3.0,3.0)
				stroke(prev,point,1,tint.darkened(0.4))
				var detail := tint*(0.71+t*0.69)
				detail.a = 1.0
				spray(point,(6+width*0.105)*(1.22-0.63*t),side,detail)
				if j%2==0:
					spray(point,6+width*0.062,-side,detail)
				prev = point


func _initialize() -> void:
	rng.seed = 318111
	tree(false)
	tree(true)
	atlas.fix_alpha_edges()
	var err := atlas.save_png("res://art/terrain/conifers.png")
	quit(err)
