extends SceneTree
## Compare the CPU contact sampler against the actual cached road triangles.
const Surface=preload("res://world/road_surface.gd")
const Road=preload("res://world/road.gd")
const Profile=preload("res://world/profile.gd")
const Scenic=preload("res://world/scenic.gd")
var errors:=0
func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func run()->void:
	var worst:=0.0
	var total:=0
	var paint_min:=1.0
	var paint_max:=0.0
	for track in 3:
		var road=Road.new(track)
		root.add_child(road)
		for variant in 7:
			var mesh:ArrayMesh=road.templates[variant][0]
			var data:=mesh.surface_get_arrays(0)
			var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
			check(vertices.size()==561 and indices.size()==3000,"bounded actual road grid")
			# Every triangle, and two nontrivial barycentric positions.
			for i in range(0,indices.size(),3):
				var a:=vertices[indices[i]]
				var b:=vertices[indices[i+1]]
				var c:=vertices[indices[i+2]]
				for point in [0.20*a+0.27*b+0.53*c,0.61*a+0.09*b+0.30*c]:
					var p:Vector3=point
					var actual:=Surface.local_offset(track,variant,-p.z,p.x)
					worst=maxf(worst,absf(p.y-actual))
					total+=1
			check(worst<0.00002,"triangle exact sampler")
			# Verify ribbon clearance between the actual asphalt triangle and
			# actual decal triangle, not merely at the shared row vertices.
			var deco: Array=road.templates[variant][1].surface_get_arrays(0)
			var dv:PackedVector3Array=deco[Mesh.ARRAY_VERTEX]
			var dc:PackedColorArray=deco[Mesh.ARRAY_COLOR]
			var di:PackedInt32Array=deco[Mesh.ARRAY_INDEX]
			for i in range(0,di.size(),3):
				var pa:=dv[di[i]]
				var pb:=dv[di[i+1]]
				var pc:=dv[di[i+2]]
				var tint:=dc[di[i]]
				if not (tint.is_equal_approx(Color("efe8cd")) or tint.is_equal_approx(Color("fbbc4e")) or tint.is_equal_approx(Color("ffa132")) or tint.is_equal_approx(Color("666375"))):
					continue
				if maxf(absf(pa.x),maxf(absf(pb.x),absf(pc.x)))>Surface.width_for(track)+0.0001 or maxf(pa.y,maxf(pb.y,pc.y))>0.12 or minf(pa.y,minf(pb.y,pc.y))<0:
					continue
				for p in [0.20*pa+0.27*pb+0.53*pc,0.61*pa+0.09*pb+0.30*pc]:
					var at:Vector3=p
					var clearance:=at.y-Surface.local_offset(track,variant,-at.z,at.x)
					paint_min=minf(paint_min,clearance)
					paint_max=maxf(paint_max,clearance)
			check(paint_min>0.005 and paint_max<0.025,"paint follows asphalt clearance")
			for x in [-Surface.width_for(track),0.0,Surface.width_for(track)]:
				check(absf(Surface.local_offset(track,variant,0.0,x)-Surface.local_offset(track,variant,100.0,x))<0.000001,"template join")
		for sector in range(-2,1000):
			var distance := float(sector*Profile.SPAN)
			for fraction in [-1.0,-0.75,-0.25,0.0,0.25,0.75,1.0]:
				var x:float=fraction*Surface.width_for(track)
				var before:=Surface.offset_at(track,distance-0.00001,x)
				var after:=Surface.offset_at(track,distance+0.00001,x)
				check(absf(before-after)<0.000002,"sector seam")
				check(absf(Surface.offset_at(track,distance,Surface.width_for(track)))<0.000001,"edge flat")
				var sample_d:=distance+37.4
				var variant:=Scenic.variant_for(sector,track)
				check(absf(Surface.offset_at(track,sample_d,x)-Surface.local_offset(track,variant,37.4,x))<0.000002,"global sampler maps correct variant")
			check(absf(Surface.centre_at(track,distance)-Profile.sample(Profile.coefficients(sector,0,track),0.0))<0.00001,"rendered center at seam")
		road.free()
	print("ROAD_SURFACE_TEST triangles sampled=",total," worst error=",worst," paint clearance=[",paint_min,",",paint_max,"]")
	print("ROAD_SURFACE_TEST_OK" if errors==0 else "ROAD_SURFACE_TEST_FAILED")
	quit(0 if errors==0 else 1)
