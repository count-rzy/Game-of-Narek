extends Node
## Lightweight, offline car audio. Physics supplies RPM, load and surface
## information; the mixer never changes motion, economy, input or saved profiles.
const Motion = preload("../driving/motion.gd")
const Ledger = preload("../economy/ledger.gd")
const Profile = preload("../world/profile.gd")
const LOOPS := {
	"engine": preload("engine.wav"), "engine_idle": preload("engine_idle.wav"),
	"engine_high": preload("engine_high.wav"),
	"road": preload("road.wav"),
	"wind": preload("wind.wav"), "gravel": preload("gravel.wav"),
	"skid": preload("skid.wav"), "garage": preload("garage.wav")
}
const EFFECTS := {
	"start": preload("start.wav"), "shift": preload("shift.wav"),
	"impact": preload("impact.wav"), "pass": preload("pass.wav"),
	"click": preload("click.wav"), "confirm": preload("confirm.wav"),
	"deny": preload("deny.wav")
}
const QUIET := -70.0
var loops: Dictionary = {}
var voices: Dictionary = {}
var mode := "garage"
var backgrounded := false
var previous_gear := 1
var previous_hits := 0
var previous_passes := 0
var rpm := 950.0
var effects_played := {} # Per-effect counters for deterministic QA.


func _ready() -> void:
	for name in LOOPS:
		var sample := (LOOPS[name] as AudioStreamWAV).duplicate() as AudioStreamWAV
		sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sample.loop_begin = 0
		# Godot 4.8 PCM forward loops may read the sample after loop_end
		# while interpolating. A duration-derived frame count points one
		# past the last frame (godotengine/godot#119778, #126555).
		# Keep the cycle's endpoint and its interpolation neighbour
		# inside actual PCM data, and preserve the prepared seam by
		# appending the first two frames as interpolation guard data.
		var frame_bytes := 4 if sample.stereo else 2
		var pcm := sample.data
		@warning_ignore("integer_division")
		var frame_count := pcm.size() / frame_bytes
		pcm.append_array(pcm.slice(0, frame_bytes * 2))
		sample.data = pcm
		sample.loop_end = maxi(1, frame_count - 1)
		var voice := AudioStreamPlayer.new()
		voice.stream = sample
		voice.volume_db = QUIET
		add_child(voice)
		loops[name] = voice
	for name in EFFECTS:
		var voice := AudioStreamPlayer.new()
		voice.stream = EFFECTS[name]
		# Impacts have their own voice so an interface click cannot cut one off.
		voice.max_polyphony = 2 if name == "impact" else 1
		add_child(voice)
		voices[name] = voice
	_sync()


func _voice(name: String) -> AudioStreamPlayer:
	return loops[name] as AudioStreamPlayer


func set_mode(next: String) -> void:
	mode = next
	_sync()
	# A previous ride's one-shots must not leak into the workshop or pause.
	# An actual crash may finish its dedicated impact voice.
	if mode != "drive":
		for name in ["start","shift","pass"]:
			if voices.has(name):
				voices[name].stop()
		if mode != "crash" and voices.has("impact"):
			voices["impact"].stop()


func set_backgrounded(value: bool) -> void:
	backgrounded = value
	_sync()
	if value:
		for voice in voices.values():
			voice.stop()


func _sync() -> void:
	for name in loops:
		var voice := _voice(name)
		var wanted: bool = not backgrounded and ((mode == "drive" and name != "garage") or (mode == "garage" and name == "garage") or (mode == "crash" and (name == "skid" or name == "gravel")))
		if wanted and not voice.playing:
			voice.volume_db = -40.0 if name == "garage" else QUIET
			voice.play()
		elif not wanted and voice.playing:
			voice.stop()
			voice.volume_db = QUIET


func new_drive(m: Motion, l: Ledger) -> void:
	previous_gear = m.gear
	previous_hits = l.hits
	previous_passes = l.passes
	rpm = 950.0
	for name in ["engine_idle", "engine", "engine_high"]:
		_voice(name).pitch_scale = 1.0
	set_mode("drive")
	effect("start", -18.0)


func effect(name: String, db := -16.0, pitch := 1.0) -> void:
	if backgrounded or not voices.has(name):
		return
	var voice := voices[name] as AudioStreamPlayer
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.play()
	effects_played[name] = effects_played.get(name, 0) + 1


func ui(kind: String) -> void:
	match kind:
		"confirm": effect("confirm", -18.0)
		"deny": effect("deny", -21.0)
		_: effect("click", -23.0)


func _mix(name: String, target: float, pitch: float, dt: float) -> void:
	var voice := _voice(name)
	var blend := 1.0-exp(-dt*(10.0 if target > voice.volume_db else 7.0))
	voice.volume_db = lerpf(voice.volume_db, target, blend)
	voice.pitch_scale = lerpf(voice.pitch_scale, pitch, blend)


func _level(amount: float, ceiling: float) -> float:
	return maxf(QUIET, ceiling + linear_to_db(maxf(0.0001, amount)))


# Compare the actual travel vector to the chassis heading. Pedal pressure
# alone isn't evidence of a locked wheel (this arcade model doesn't simulate
# ABS lock-up), and low-speed steering shouldn't trigger a tyre scream.
func slip_amount(m: Motion) -> float:
	var side_slip := absf(m.lateral+sin(m.heading)*m.speed)
	var slip_ratio := side_slip/maxf(m.speed,5.0)
	var demand := smoothstep(0.12,0.34,slip_ratio)*smoothstep(10.0,21.0,m.speed)
	# Packed snow and slick wet asphalt make much less dry-rubber squeal.
	var dry_grip := lerpf(1.0,0.48,m.weather.road_wetness)
	if m.path.route == Profile.WINTER:
		dry_grip *= 0.28
	return demand*dry_grip*(1.0-m.shoulder)


func update_drive(dt: float, m: Motion, l: Ledger) -> void:
	if mode != "drive" or backgrounded:
		return
	var velocity := clampf(m.speed/52.0,0.0,1.0)
	var rev_fraction := clampf((m.revs-0.13)/0.87,0.0,1.0)
	var target_rpm := 950.0+4220.0*rev_fraction
	# No fixed speed-based engine bed: RPM falls with an upshift while lifting
	# the throttle also softens the engine load (but doesn't kill the motor).
	if m.shift_time > 0.0:
		target_rpm *= 0.91
	rpm = lerpf(rpm,maxf(950.0,target_rpm),1.0-exp(-dt*7.5))
	var throttle_load := m.throttle*(1.0-0.78*m.brake_pressure)
	var mid := smoothstep(1300.0,2700.0,rpm)*smoothstep(0.5,3.8,m.speed)
	# Three genuine recordings, equal-power crossfades. Keep the close mic
	# high register in proportion; the cabin remains the primary body.
	var high := smoothstep(3400.0,5150.0,rpm)*0.66*mid
	var motor_gain := -22.0 + 7.0*throttle_load - (2.5 if m.shift_time > 0 else 0.0)
	_mix("engine_idle", _level(sqrt(1.0-mid),motor_gain),lerpf(0.96,1.08,smoothstep(950.0,2650.0,rpm)),dt)
	_mix("engine", _level(sqrt(maxf(0.0,mid-high)),motor_gain),lerpf(0.88,1.14,clampf((rpm-1400.0)/3600.0,0.0,1.0)),dt)
	_mix("engine_high", _level(sqrt(high),motor_gain-1.8),lerpf(0.94,1.12,smoothstep(3100.0,5200.0,rpm)),dt)
	var rolling := smoothstep(0.025,0.70,velocity)
	_mix("road", _level(rolling*(1.0-0.42*m.shoulder),-24.0),lerpf(0.94,1.04,velocity),dt)
	_mix("wind", _level(pow(velocity,1.9),-37.0),1.0,dt)
	# Actual surface recordings, no 56 Hz artificial periodic chatter.
	var gravel := smoothstep(0.12,0.92,m.shoulder)*clampf(m.speed/13.0,0.0,1.0)
	_mix("gravel",_level(gravel,-24.0),lerpf(0.88,1.06,velocity),dt)
	_mix("skid",_level(slip_amount(m),-28.0),lerpf(0.94,1.05,velocity),dt)
	if m.gear != previous_gear:
		effect("shift",-25.0,1.03 if m.gear > previous_gear else 0.94)
	previous_gear = m.gear
	if l.hits > previous_hits:
		effect("impact",lerpf(-16.0,-5.0,clampf(float(l.last_damage)/75.0,0.0,1.0)),1.08 if l.last_damage < 20 else 0.82)
	previous_hits = l.hits
	if l.passes > previous_passes:
		effect("pass",-26.0,0.98+velocity*0.08)
	previous_passes = l.passes

func crash_tail(time: float) -> void:
	if mode!="crash" or backgrounded:
		return
	var fade := exp(-time*4.9)
	_voice("skid").volume_db = _level(fade,-31.0)
	_voice("gravel").volume_db = _level(fade,-34.0)


func shutdown() -> void:
	# Explicitly release stream playbacks before the audio server is torn down.
	set_backgrounded(true)
	for voice in loops.values():
		voice.stream = null
	for voice in voices.values():
		voice.stream = null
	loops.clear()
	voices.clear()
