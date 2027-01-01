extends SceneTree
## Geometry-level GT validation complements visual reviews. All mesh queries
## use the actual game car, not a separate mock or imported screenshot.
const Body = preload("res://art/fastback.gd")
const Catalog = preload("res://garage/catalog.gd")
var failed := false
var game


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool,label: String) -> void:
	if not ok:
		failed=true
		printerr("FAIL GT ",label)


func project(v: Vector3,xy: bool) -> Vector2:
	return Vector2(v.x,v.y if xy else v.z)


# Intersect a projected line with actual indexed triangles (local mesh space).
# For the fascia take the outermost Z; for the deck take the uppermost Y,
# excluding roof geometry well above the beltline.
func hit(mesh: ArrayMesh,at: Vector2,xy: bool,rear: bool) -> float:
	var data:=mesh.surface_get_arrays(0)
	var v: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var depth := -100.0 if rear else 100.0
	for k in range(0,ids.size(),3):
		var a:=v[ids[k]];var b:=v[ids[k+1]];var c:=v[ids[k+2]]
		if not xy and maxf(a.y,maxf(b.y,c.y))>1.085: continue
		var p:=project(a,xy);var q:=project(b,xy);var r:=project(c,xy)
		var pq:=q-p;var pr:=r-p;var det:=pq.cross(pr)
		if absf(det)<0.0000001: continue
		var u:=(at-p).cross(pr)/det
		var w:=pq.cross(at-p)/det
		if minf(u,minf(w,1.0-u-w))< -0.0001: continue
		var d:=a*(1.0-u-w)+b*u+c*w
		var value:=d.z if xy else d.y
		depth=maxf(depth,value) if rear else minf(depth,value)
	return depth


func stats(node: Node) -> Vector2i:
	var n:=Vector2i.ZERO
	if node is MeshInstance3D and node.mesh!=null and node.visible:
		var material:=node.get_active_material(0) as ShaderMaterial
		if material!=null and material.shader.resource_path.ends_with("contact.gdshader"): return n
		for surface in node.mesh.get_surface_count():
			var ar: Array=node.mesh.surface_get_arrays(surface)
			var ids: PackedInt32Array=ar[Mesh.ARRAY_INDEX]
			if ids==null: continue
			var v: PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
			n.y+=1
			for k in range(0,ids.size(),3):
				if (v[ids[k+1]]-v[ids[k]]).cross(v[ids[k+2]]-v[ids[k]]).length_squared()>0.000000000001:
					n.x+=1
	for child in node.get_children(): n+=stats(child)
	return n


func geometry() -> void:
	var car=game.car
	var body: ArrayMesh=car.shell.get_node("Weathered steel").mesh
	var detail: ArrayMesh=car.shell.get_node("Chrome and trim").mesh
	var glass: ArrayMesh=car.shell.get_node("Glass").mesh
	var body_v: PackedVector3Array=body.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var detail_data:=detail.surface_get_arrays(0)
	var d_vertices: PackedVector3Array=detail_data[Mesh.ARRAY_VERTEX]
	var d_colors: PackedColorArray=detail_data[Mesh.ARRAY_COLOR]
	var new_lamps:=0
	var apron_front:=0
	var apron_rear:=0
	var crown:=0.0
	for i in body_v.size():
		var p:=body_v[i]
		crown=maxf(crown,p.y)
		if p.y>0.25 and p.y<0.501 and p.z< -2.19: apron_front+=1
		if p.y>0.27 and p.y<0.52 and p.z>2.13: apron_rear+=1
	for i in d_vertices.size():
		if d_vertices[i].z< -2.26 and d_colors[i].a>0.93 and d_colors[i].a<0.97: new_lamps+=1
	check(apron_front>350 and apron_rear>350,"volumetric painted front and rear apron")
	check(crown>=1.34 and crown<=1.38,"revised roof crown")
	check(new_lamps>400,"actual four optical reflector/projector assemblies")
	var crease:=Body.side_point(0.0,0.70,1.0).x-Body.side_point(0.0,0.45,1.0).x
	check(crease>=0.065,"pressed character line has real depth")
	var fascia_margin:=1.0
	for rear: bool in [false,true]:
		for at: Vector2 in ([Vector2(0.0,0.65),Vector2(0.42,0.657),Vector2(-0.643,0.657)] if not rear else [Vector2(0.0,0.792),Vector2(0.54,0.727),Vector2(-0.74,0.721)]):
			var skin:=hit(body,at,true,rear)
			var inset:=hit(detail,at,true,rear)
			check(absf(skin)<2.5 and absf(inset)<2.5,"fascia and metal exist at sampled point")
			var visible: float=(inset-skin)*(1.0 if rear else -1.0)
			fascia_margin=minf(fascia_margin,visible)
			check(visible>0.002,"visible inset fascia "+str(at)+" "+str(visible))
	# Body deck remains beneath the tapered window rail near both ends.
	# The revised side closure is a continuous sheet, not a free sail panel.
	var cabin_margin:=0.0
	var sections:=Body.canopy_rows()
	var rails: Array=sections[0].duplicate()
	rails.append_array(sections[1].slice(1));rails.append_array(sections[2].slice(1))
	for row: Vector4 in rails:
		if row.x> -0.72 and row.x<1.29: continue
		var factor:=smoothstep(-0.89,-0.72,row.x)*(1.0-smoothstep(1.49,1.70,row.x))
		var x:=lerpf(row.z,Body.half_width(row.x)*0.845,factor)
		for side: float in [-1,1]:
			var deck:=hit(body,Vector2(side*x,row.x),false,true)
			var expected:=Body.deck_y(row.x,x)-0.005
			check(deck>0.6 and absf(deck-expected)<0.035,"sealed side/deck rail "+str(row.x))
			cabin_margin=maxf(cabin_margin,absf(deck-expected))
	check(glass.surface_get_array_len(0)>2000,"curved window surfaces")
	print("GT_SHAPE crown=",crown," press_depth=",crease," fascia_margin=",fascia_margin," deck_gap=",cabin_margin," headlights=",new_lamps)


func wheels_and_styles() -> void:
	var car=game.car
	var l=game.ledger
	l.runs=9;l.balance=900
	for q in [["paint","blue"],["rims","bronze"],["rims","silver"],["aero","street"],["aero","track"],["lights","led"],["suspension","coil"]]:
		check(l.buy(q[0],q[1]),"buy "+q[1])
	check(l.install("paint","blue"),"blue lacquer purchased and fit")
	check(l.restore(1) and l.restore(2),"full restored finish")
	for rim in ["steel","bronze","silver"]:
		if l.installed.rims!=rim: check(l.install("rims",rim),"install "+rim)
		for kit in ["stock","street","track"]:
			if l.installed.aero!=kit: check(l.install("aero",kit),"install "+kit)
			game.enter_garage()
			var counts:=stats(car)
			check(counts.y==(8 if kit=="stock" else 9),"fixed draw surface budget")
			check(counts.x>45000 and counts.x<69000,"single-player GT triangle budget")
			var mesh: ArrayMesh=car.wheels[0].get_child(0).mesh
			var ar:=mesh.surface_get_arrays(0)
			var v: PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
			var c: PackedColorArray=ar[Mesh.ARRAY_COLOR]
			var tyre:=0.0;var alloy:=0.0
			for i in v.size():
				var radius:=Vector2(v[i].y,v[i].z).length()
				if c[i].a<0.75: tyre=maxf(tyre,radius)
				else: alloy=maxf(alloy,radius)
			check(absf(tyre-0.347)<0.001,"preserve contact radius")
			check(alloy>0.238,"larger visible alloy diameter")
			print("GT_BUDGET ",rim," ",kit," triangles=",counts.x," surfaces=",counts.y," tire=",tyre," rim=",alloy)
	check(l.install("lights","led"),"optics upgrade")
	check(l.install("suspension","coil"),"suspension upgrade")
	game.enter_garage()
	check(car.brake.get_shader_parameter("lens_type")==2 and car.chrome.get_shader_parameter("lens_type")==2,"real optics applied")
	check(car.rust.get_shader_parameter("finish_level")==2.0 and car.rust.get_shader_parameter("enamel")==Catalog.value(l.installed,"paint"),"real finish applied")
	car.damage(14,3)
	check(car.rust.get_shader_parameter("wear").x>0.0 and car.brake.get_shader_parameter("wear").x>0.0,"damage shader preserved")
	game.restart()
	game.hud.fingers[0]="gas"
	for i in 200: game._physics_process(1.0/60.0)
	check(game.motion.distance>8.0 and l.earned>0 and not game.stopped,"real upgraded drive")
	check(car.aero.mesh!=null and car.ride_height< -0.05,"lower stance actual pose")
	game.hud.fingers.clear()
	game.finish_drive();game.enter_garage()


func run() -> void:
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	root.add_child(game);game.set_physics_process(false)
	for i in 3: await process_frame
	geometry()
	wheels_and_styles()
	game.sound.shutdown();game.queue_free()
	await process_frame;await create_timer(0.35).timeout
	if not failed: print("GT_MODEL_TEST_OK")
	quit(1 if failed else 0)
