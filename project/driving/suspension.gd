extends RefCounted
## Four ground-constrained unsprung wheels and a sprung body; the arcade
## longitudinal/lateral controller remains authoritative for driving & impacts.
## All lengths are metres, angles radians, time seconds.
const Profile = preload("../world/profile.gd")
const Surface = preload("../world/road_surface.gd")
const Scenic = preload("../world/scenic.gd")
const WHEEL_X := 0.896
const FRONT_Z := -1.39
const REAR_Z := 1.39
const WHEEL_Y := 0.348
const RADIUS := 0.347
const FRONT_INSET := 0.049
const REAR_INSET := 0.026
const MOUNTS := [Vector2(-WHEEL_X,FRONT_Z),Vector2(-WHEEL_X,REAR_Z),
	Vector2(WHEEL_X,FRONT_Z),Vector2(WHEEL_X,REAR_Z)]
const SUM_X2 := 4.0*WHEEL_X*WHEEL_X
const SUM_Z2 := 4.0*REAR_Z*REAR_Z
const STEP_MAX := 1.0/120.0

var profile: Profile
var track: int
var travel := 1.0
var frequency := 1.72
var damping_ratio := 0.68
var offsets := PackedFloat32Array([0.0,0.0,0.0,0.0])
var compression := PackedFloat32Array([0.0,0.0,0.0,0.0])
var surface_heights := PackedFloat32Array([0.0,0.0,0.0,0.0])
var contact_errors := PackedFloat32Array([0.0,0.0,0.0,0.0])
var root_height := 0.0
var heave := 0.0
var pitch := 0.0
var roll := 0.0
var heave_velocity := 0.0
var pitch_velocity := 0.0
var roll_velocity := 0.0
var support_pitch := 0.0
var support_roll := 0.0
var bump_stops := 0

func _init(route := Profile.ALPINE) -> void:
	track=route
	profile=Profile.new(route)

func configure(multiplier: float) -> void:
	travel=clampf(multiplier,0.55,1.0)
	var firmness: float=(1.0-travel)/0.45
	frequency=lerpf(1.72,2.35,firmness)
	damping_ratio=lerpf(0.68,0.86,firmness)

func ground_at(d: float,x: float) -> float:
	var centre:=Surface.centre_at(track,d)
	var lateral:=x-centre
	var base:=profile.height_at(d)
	if absf(lateral)<=profile.width:
		return base+Surface.offset_at(track,d,lateral)
	if track!=Profile.JAPAN:
		# Asphalt edge abuts the existing 12 mm lower gravel/snow strip.
		return base-0.012*smoothstep(profile.width,profile.width+0.05,absf(lateral))
	# A legal turn can reach the very edge of the Japanese street. Sample
	# the existing raised curb (or rural low shoulder) where applicable.
	var sector:=Profile.sector(d)
	var variant:=Scenic.variant_for(sector,track)
	var local:=d-sector*Profile.SPAN
	var country:=Scenic.rural(track,variant)
	var fade:=smoothstep(0.0,12.0,minf(local,Profile.SPAN-local)) if country else 0.0
	var curb:=lerpf(0.15,0.045,fade)
	return base+curb*smoothstep(profile.width,profile.width+0.05,absf(lateral))

static func visual_steering(angle: float) -> float:
	# KX-81's larger wheel requires less maximum visual lock; the arcade
	# horizontal steering/lateral controller is unchanged.
	return angle*0.61

func contacts(d: float,x: float,heading: float,grade: float,steering: float) -> PackedFloat32Array:
	# Sample each visible tire footprint at its own x/z on the rendered
	# road. The lower point of the steered/graded wheel circle is projected
	# onto the vertical ray; the Y-only strut motion is solved iteratively.
	root_height=ground_at(d,x)
	var basis:=Basis.from_euler(Vector3(atan(grade),heading,0.0))
	var result:=PackedFloat32Array()
	for i in MOUNTS.size():
		var mount: Vector2=MOUNTS[i]
		var front:=mount.y<0.0
		var turn:=Basis(Vector3.UP,-visual_steering(steering) if front else 0.0)
		var inset:=FRONT_INSET if front else REAR_INSET
		var centre:=Vector3(mount.x,WHEEL_Y,mount.y)+turn*Vector3(-signf(mount.x)*inset,0.0,0.0)
		var axis: Vector3=(basis*turn*Vector3.RIGHT).normalized()
		var lower: Vector3=-(Vector3.UP-axis*axis.y).normalized()*RADIUS
		var patch: Vector3=basis*centre+lower
		var hit:=ground_at(d-patch.z,x+patch.x)
		var delta: float=(hit+0.001-root_height-patch.y)/maxf(0.90,basis.y.y)
		var shifted: Vector3=patch+basis.y*delta
		hit=ground_at(d-shifted.z,x+shifted.x)
		delta+=(hit+0.001-root_height-shifted.y)/maxf(0.90,basis.y.y)
		shifted=patch+basis.y*delta
		result.append(delta)
		surface_heights[i]=hit
		contact_errors[i]=root_height+shifted.y-hit-0.001
	return result

func _support(values: PackedFloat32Array) -> void:
	support_pitch=0.0
	support_roll=0.0
	for i in MOUNTS.size():
		support_pitch-=MOUNTS[i].y*values[i]/SUM_Z2
		support_roll+=MOUNTS[i].x*values[i]/SUM_X2

func reset_samples(values: PackedFloat32Array) -> void:
	offsets=values.duplicate()
	_support(offsets)
	heave=0.0
	for u in offsets: heave+=u*0.25
	pitch=support_pitch
	roll=support_roll
	heave_velocity=0.0
	pitch_velocity=0.0
	roll_velocity=0.0
	bump_stops=0
	_apply_limits()

func snap(d: float,x: float,heading: float,grade: float,steering: float) -> void:
	reset_samples(contacts(d,x,heading,grade,steering))

func advance(dt: float,d: float,x: float,heading: float,grade: float,steering: float,accel: float,lateral_accel: float) -> void:
	solve(dt,contacts(d,x,heading,grade,steering),accel,lateral_accel)

func reconcile(d: float,x: float,heading: float,grade: float,steering: float) -> void:
	# The existing collision model can reposition the car after its regular
	# integration tick. Refit contacts without advancing time or resetting
	# sprung-body momentum, preventing a one-frame tire/road mismatch.
	offsets=contacts(d,x,heading,grade,steering)
	_support(offsets)
	_apply_limits()

func solve(dt: float,samples: PackedFloat32Array,accel: float,lateral_accel: float) -> void:
	if dt<=0.0: return
	# Exact fixed substeps and linearly interpolated ground motion. Each
	# wheel exerts its own spring and damper force; summing moment arms gives
	# chassis heave, pitch and roll. The static preload is the ride height.
	var count:=maxi(1,ceili(dt/STEP_MAX))
	var h:=dt/count
	var k:=pow(TAU*frequency,2.0)
	var c:=2.0*damping_ratio*sqrt(k)
	var target_pitch:=clampf(accel*0.0055*travel,-0.075,0.075)
	var target_roll:=clampf(lateral_accel*0.0057*travel,-0.065,0.065)
	for step in count:
		var f:=float(step+1)/count
		var force_heave:=0.0
		var force_pitch:=0.0
		var force_roll:=0.0
		for i in MOUNTS.size():
			var mount: Vector2=MOUNTS[i]
			var ground:=lerpf(offsets[i],samples[i],f)
			var ground_velocity:=clampf((samples[i]-offsets[i])/dt,-1.4,1.4)
			var body:=heave+roll*mount.x-pitch*mount.y
			var body_velocity:=heave_velocity+roll_velocity*mount.x-pitch_velocity*mount.y
			var force:=k*(ground-body)+c*(ground_velocity-body_velocity)
			force_heave+=force*0.25
			force_pitch-=force*mount.y/SUM_Z2
			force_roll+=force*mount.x/SUM_X2
		# Inertial weight transfer acts on the sprung body, never on grants,
		# horizontal velocity, grip, collision bounds or the wheel contacts.
		heave_velocity+=force_heave*h
		pitch_velocity+=(force_pitch+k*target_pitch)*h
		roll_velocity+=(force_roll+k*target_roll)*h
		heave+=heave_velocity*h
		pitch+=pitch_velocity*h
		roll+=roll_velocity*h
	offsets=samples.duplicate()
	_support(offsets)
	_apply_limits()

func _apply_limits() -> void:
	# Mechanical bump/droop stops. Project the body into the feasible
	# four-strut travel envelope, preserving exact ground contacts.
	var max_compression:=0.092*travel
	var max_droop:=0.122*travel
	var span:=max_compression+max_droop
	pitch=clampf(pitch,-0.075,0.075)
	roll=clampf(roll,-0.065,0.065)
	var scale:=1.0
	for i in MOUNTS.size():
		for j in MOUNTS.size():
			var a: Vector2=MOUNTS[i]-MOUNTS[j]
			var angle_delta:=roll*a.x-pitch*a.y
			if angle_delta< -0.000001:
				scale=minf(scale,clampf((span-(offsets[i]-offsets[j]))/-angle_delta,0.0,1.0))
	if scale<0.9999:
		pitch*=scale
		roll*=scale
		pitch_velocity*=scale
		roll_velocity*=scale
		bump_stops+=1
	var lo:=-100.0
	var hi:=100.0
	for i in MOUNTS.size():
		var mount: Vector2=MOUNTS[i]
		var corner:=roll*mount.x-pitch*mount.y
		lo=maxf(lo,offsets[i]-corner-max_compression)
		hi=minf(hi,offsets[i]-corner+max_droop)
	if lo>hi:
		# Extreme contact disparity cannot create an airborne/payout exploit.
		# Keep wheels grounded; the chassis centres between the travel stops.
		heave=(lo+hi)*0.5
		heave_velocity=0.0
		bump_stops+=1
	elif heave<lo or heave>hi:
		heave=clampf(heave,lo,hi)
		heave_velocity=0.0
		bump_stops+=1
	for i in MOUNTS.size():
		var mount: Vector2=MOUNTS[i]
		compression[i]=offsets[i]-(heave+roll*mount.x-pitch*mount.y)
