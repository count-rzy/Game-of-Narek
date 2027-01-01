extends SceneTree
## Pure response tests and the real game's wheel/contact/shell transforms.
const Suspension = preload("res://driving/suspension.gd")
const Profile = preload("res://world/profile.gd")
const Surface = preload("res://world/road_surface.gd")
const Fastback = preload("res://art/fastback.gd")
const Scenic = preload("res://world/scenic.gd")
const ZERO := [0.0,0.0,0.0,0.0]
var failed:=false
var game
var sample_count:=0
var max_gap:=0.0
var max_visible:= -10.0

func _initialize() -> void: run.call_deferred()
func check(ok: bool,label: String) -> void:
	if not ok:
		printerr("FAIL SUSPENSION ",label)
		failed=true

func responses() -> void:
	var zero:=PackedFloat32Array(ZERO)
	var bump:=PackedFloat32Array([0.055,0.0,0.0,0.0])
	var comfort:=Suspension.new()
	comfort.reset_samples(zero)
	comfort.solve(1.0/60.0,bump,0.0,0.0)
	check(comfort.offsets[0]>0.05 and comfort.offsets[1]==0.0 and comfort.offsets[2]==0.0 and comfort.offsets[3]==0.0,"one wheel rises; all other contacts stay put")
	var peak_heave:=absf(comfort.heave)
	var peak_roll:=absf(comfort.roll)
	var peak_pitch:=absf(comfort.pitch)
	for i in 20:
		comfort.solve(1.0/60.0,bump,0.0,0.0)
		peak_heave=maxf(peak_heave,absf(comfort.heave))
		peak_roll=maxf(peak_roll,absf(comfort.roll))
		peak_pitch=maxf(peak_pitch,absf(comfort.pitch))
	check(peak_heave>0.010 and peak_heave<0.035 and peak_roll>0.006 and peak_pitch>0.003,"four spring forces rock the chassis on a single bump")
	for i in 120: comfort.solve(1.0/60.0,zero,0.0,0.0)
	check(absf(comfort.heave)<0.0005 and absf(comfort.roll)<0.0005 and absf(comfort.pitch)<0.0005 and absf(comfort.heave_velocity)<0.003,"stable damped return to rest")
	var rolls:=PackedFloat32Array()
	var pitches:=PackedFloat32Array()
	var previous_frequency:=0.0
	for style: float in [1.0,0.75,0.55]:
		var sprung:=Suspension.new()
		sprung.configure(style)
		sprung.reset_samples(zero)
		for i in 90: sprung.solve(1.0/60.0,zero,-9.0,7.0)
		check(sprung.pitch< -0.015 and sprung.roll>0.012,"brake dive and corner weight transfer")
		check(sprung.frequency>previous_frequency and sprung.damping_ratio>=0.68,"sport suspension increases spring rate and damping")
		previous_frequency=sprung.frequency
		rolls.append(absf(sprung.roll));pitches.append(absf(sprung.pitch))
		for i in 4: check(absf(sprung.compression[i])<=0.123*style+0.001,"compression/droop constrained")
	check(rolls[0]>rolls[1] and rolls[1]>rolls[2] and pitches[0]>pitches[1] and pitches[1]>pitches[2],"coilovers and sport visibly reduce weight transfer")
	print("SPRINGS bump peak %.1f mm, %.2f/%.2f deg; roll=%s pitch=%s" % [peak_heave*1000.0,rad_to_deg(peak_roll),rad_to_deg(peak_pitch),str(rolls),str(pitches)])
	var poses: Array[Vector3]=[]
	for hz: int in [30,60,120]:
		var spring:=Suspension.new()
		spring.reset_samples(zero)
		for tick in 2*hz:
			var t:=float(tick+1)/hz
			spring.solve(1.0/hz,PackedFloat32Array([0.025*sin(t*7),0.015*cos(t*5),0.006*sin(t*3),0.022*cos(t*9)]),4*sin(t*3.0),5*cos(t*2.0))
		poses.append(Vector3(spring.heave,spring.pitch,spring.roll))
	check(poses[0].distance_to(poses[2])<0.004 and poses[1].distance_to(poses[2])<0.002,"stable fixed substeps across 30/60/120 Hz")

func sample_routes() -> void:
	for route in [Profile.ALPINE,Profile.WINTER,Profile.JAPAN]:
		var path:=Profile.new(route)
		var spring:=Suspension.new(route)
		var highest:=0.0
		var lowest:=0.0
		var differential:=0.0
		var bridge_hits:=0
		var maximum_travel:=0.0
		for step in range(0,2001,3):
			var d:=float(step)
			var t:=path.locate(d)
			var grade:=Profile.slope(path.rise,t)
			var heading:=-atan(Profile.slope(path.bend,t))
			var x:=Surface.centre_at(route,d)+path.lane*(1.0 if step%2==0 else -1.0)
			var samples:=spring.contacts(d,x,heading,grade,0.16*sin(d*0.03))
			highest=maxf(highest,grade);lowest=minf(lowest,grade)
			differential=maxf(differential,absf(samples[0]-samples[2]))
			for u in samples: maximum_travel=maxf(maximum_travel,absf(u))
			if Scenic.bridge(route,Scenic.variant_for(Profile.sector(d),route)): bridge_hits+=1
			check(samples.size()==4 and absf(samples[0])<0.25 and absf(samples[1])<0.25 and absf(samples[2])<0.25 and absf(samples[3])<0.25,"bounded terrain contact travel")
		check(highest>0.002 and lowest< -0.002,"route rises and descends")
		check(differential>0.008,"separate left/right contact heights")
		if route!=Profile.JAPAN: check(bridge_hits>0,"bridge span included")
		print("CONTACT ROUTE ",route," grade=",lowest,"/",highest," left/right delta=",differential," max travel=",maximum_travel," bridge points=",bridge_hits)

func assert_visual_contact(label: String, check_mesh := true) -> void:
	var spring: Suspension=game.motion.suspension
	for wheel: Node3D in game.car.wheels:
		var mesh:=wheel.get_child(0) as MeshInstance3D
		# Recalculate independent ground contact from actual rendered transforms,
		# to catch wheel offsets that are omitted or incorrectly applied.
		var centre: Vector3=wheel.global_transform*Vector3(mesh.position.x,0,0)
		var axis:= (wheel.global_transform.basis*Vector3.RIGHT).normalized()
		var bottom:=centre-(Vector3.UP-axis*axis.y).normalized()*Suspension.RADIUS
		var d: float=game.road.origin*Profile.SPAN-bottom.z
		var hit:=spring.ground_at(d,bottom.x)
		var gap:=bottom.y-hit
		max_gap=maxf(max_gap,absf(gap))
		check(absf(gap-0.001)<0.008,label+" tyre stays on surface (%.4f m)" % gap)
		if check_mesh:
			var transform: Transform3D=game.car.shell.global_transform.affine_inverse()*mesh.global_transform
			var verts: PackedVector3Array=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(0,verts.size(),2):
				var p: Vector3=transform*verts[i]
				var edge:=Fastback.underside(p.z)
				if p.y<=edge+0.004: continue
				var shoulder:=Fastback.profile(p.z).y-0.105
				var t:=clampf((p.y-edge)/maxf(0.001,shoulder-edge),0.0,1.0)
				var extent:=absf(Fastback.side_point(p.z,t,signf(p.x)).x)
				max_visible=maxf(max_visible,absf(p.x)-extent)
				sample_count+=1
				if absf(p.x)-extent>0.008:
					check(false,label+" exterior tyre clipping")
					break

func real_scene() -> void:
	game=load("res://drive.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	game.set_physics_process(false)
	for i in 3: await process_frame
	for route in [Profile.ALPINE,Profile.WINTER,Profile.JAPAN]:
		var style: String=["factory","firm","coil"][route]
		var rim: String=["steel","bronze","silver"][route]
		game.ledger.installed.suspension=style
		game.ledger.installed.rims=rim
		game.shop.route=route
		game.restart()
		for d: float in [15.5,116.3,216.0,282.0,561.7,1142.0]:
			game.motion.distance=d
			game.motion.x=Surface.centre_at(route,d)+game.motion.path.lane*0.7
			var t: float=game.motion.path.locate(d)
			game.motion.heading=-atan(Profile.slope(game.motion.path.bend,t))
			game.motion.speed=0
			game.motion.steer=0
			game._update_scene(0.0,true)
			var cash: int=game.ledger.balance
			var earned: int=game.ledger.earned
			assert_visual_contact("route%d %s static %.1fm" % [route,style,d])
			for direction: float in [-1.0,1.0]:
				game.motion.steer=direction
				for loaded_tick in 45:
					game.motion.suspension.advance(1.0/60.0,d,game.motion.x,game.motion.heading,game.motion.grade,game.motion.wheel_angle(),-12.0,direction*12.0)
				game._update_scene(0.0,false)
				assert_visual_contact("route%d %s sustained loaded lock" % [route,style])
				for i in 4: check(game.motion.suspension.compression[i]<=0.092*game.motion.suspension.travel+0.001,"loaded strut stays inside bump stop")
			check(game.ledger.balance==cash and game.ledger.earned==earned,"visual suspension cannot grant money")
		# A genuine touch throttle and brake session through Drive's entrypoint.
		game.restart()
		game.hud.fingers[0]="gas"
		var max_heave:=0.0
		var difference:=0.0
		for i in 340:
			game._physics_process(1.0/60.0)
			if i%32==0:
				max_heave=maxf(max_heave,absf(game.motion.suspension.heave))
				difference=maxf(difference,absf(game.motion.suspension.offsets[0]-game.motion.suspension.offsets[2]))
				assert_visual_contact("live throttle route%d" % route,i%64==0)
		game.hud.fingers.erase(0)
		game.hud.fingers[1]="brake"
		for i in 180:
			game._physics_process(1.0/60.0)
			if i%30==0: assert_visual_contact("live braking route%d" % route,i%60==0)
		game.hud.fingers.clear()
		check(not game.stopped and game.motion.distance>20.0,"real drive remains playable")
		check(difference>0.004,"independent live travel")
		print("LIVE ROUTE ",route," body heave=",max_heave," contact difference=",difference)
		game.finish_drive()
		game.enter_garage()
		for wheel: Node3D in game.car.wheels: check(is_equal_approx(wheel.position.y,Suspension.WHEEL_Y),"garage resets suspension travel")
		check(is_equal_approx(game.car.shell.position.y,game.car.ride_height),"garage ride height preserved")
	# An actual low-speed rear contact repositions Drive's Motion *after*
	# its ordinary advance. The grounded visual wheels must follow immediately
	# without a second simulation step or an extra wallet grant.
	game.shop.route=Profile.ALPINE
	game.restart()
	game.motion.distance=215.43
	game.motion.x=Surface.centre_at(Profile.ALPINE,215.43)+game.motion.path.lane
	game.motion.speed=18.0
	game.traffic.vehicles[0].place(219.60,1,15.0)
	game._update_scene(0.0,true)
	game.hud.fingers.clear()
	var before_hits: int=game.ledger.hits
	game._physics_process(1.0/60.0)
	check(game.ledger.hits==before_hits+1 and not game.crash_active,"real soft collision reposition")
	assert_visual_contact("soft collision contact reconciliation")
	print("VISUAL WHEEL CONTACT max_gap=",max_gap," visible_breach=",max_visible," samples=",sample_count)
	game.sound.shutdown();game.queue_free()
	await process_frame
	await create_timer(0.35).timeout

func run() -> void:
	responses()
	sample_routes()
	await real_scene()
	if not failed: print("SUSPENSION_TEST_OK")
	quit(1 if failed else 0)
