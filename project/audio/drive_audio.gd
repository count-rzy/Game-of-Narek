extends Node
## Lightweight, offline car audio. Physics supplies RPM, load and surface
## information; the mixer never changes motion, economy, input or saved profiles.
const Motion = preload("../driving/motion.gd")
const Ledger = preload("../economy/ledger.gd")
const LOOPS := {
	"engine": preload("engine.wav"), "engine_idle": preload("engine_idle.wav"),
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
		sample.loop_end = roundi(sample.get_length()*sample.mix_rate)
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
			voice.volume_db = -33.0 if name == "garage" else QUIET
			voice.play()
		elif not wanted and voice.playing:
			voice.stop()
			voice.volume_db = QUIET


func new_drive(m: Motion, l: Ledger) -> void:
	previous_gear = m.gear
	previous_hits = l.hits
	previous_passes = l.passes
	rpm = 950.0
	set_mode("drive")
	effect("start", -17.0)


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
		"confirm": effect("confirm", -15.0)
		"deny": effect("deny", -19.0)
		_: effect("click", -21.0)


func _mix(name: String, target: float, pitch: float, dt: float) -> void:
	var voice := _voice(name)
	var blend := 1.0-exp(-dt*9.0)
	voice.volume_db = lerpf(voice.volume_db, target, blend)
	voice.pitch_scale = lerpf(voice.pitch_scale, pitch, blend)


func _level(amount: float, ceiling: float) -> float:
	return maxf(QUIET, ceiling + linear_to_db(maxf(0.0001, amount)))


func update_drive(dt: float, m: Motion, l: Ledger) -> void:
	if mode != "drive" or backgrounded:
		return
	var velocity := clampf(m.speed/52.0,0.0,1.0)
	var target_rpm := maxf(900.0, 850.0 + 4200.0*m.revs + 160.0*m.throttle)
	if m.shift_time > 0.0:
		target_rpm *= 0.79
	rpm = lerpf(rpm,target_rpm,1.0-exp(-dt*6.5))
	# Real idle and exhaust recordings crossfade rather than one pitched oscillator.
	var load := smoothstep(1.2,13.0,m.speed)*(0.65+0.35*m.throttle)
	var motor_gain := -20.0 + 3.0*m.throttle - (3.0 if m.shift_time > 0 else 0.0)
	_mix("engine_idle", _level(sqrt(1.0-load),motor_gain),lerpf(0.97,1.08,smoothstep(900.0,3800.0,rpm)),dt)
	_mix("engine", _level(sqrt(load),motor_gain),lerpf(0.94,1.13,clampf((rpm-900.0)/4200.0,0.0,1.0)),dt)
	_mix("road", _level(smoothstep(0.0,0.65,velocity),-22.0),1.0,dt)
	_mix("wind", _level(pow(velocity,1.8),-34.0),1.0,dt)
	var gravel := m.shoulder*clampf(m.speed/12.0,0.0,1.0)
	_mix("gravel",_level(gravel,-20.0),0.65+velocity*0.7,dt)
	var slip := absf(m.lateral+sin(m.heading)*m.speed)
	var squeal := clampf(slip/5.5,0.0,1.0)*smoothstep(0.16,0.6,velocity)
	squeal = maxf(squeal,0.42*m.brake_pressure*smoothstep(0.37,0.9,velocity))
	_mix("skid",_level(squeal*(1.0-m.shoulder),-24.0),0.8+velocity*0.24,dt)
	if m.gear != previous_gear:
		effect("shift",-24.0,1.05 if m.gear > previous_gear else 0.87)
	previous_gear = m.gear
	if l.hits > previous_hits:
		effect("impact",lerpf(-16.0,-5.0,clampf(float(l.last_damage)/75.0,0.0,1.0)),1.08 if l.last_damage < 20 else 0.82)
	previous_hits = l.hits
	if l.passes > previous_passes:
		effect("pass",-21.0,0.95+velocity*0.2)
	previous_passes = l.passes

func crash_tail(time: float) -> void:
	if mode!="crash" or backgrounded:
		return
	var fade := exp(-time*4.9)
	_voice("skid").volume_db = _level(fade,-27.0)
	_voice("gravel").volume_db = _level(fade,-31.0)


func shutdown() -> void:
	# Explicitly release stream playbacks before the audio server is torn down.
	set_backgrounded(true)
	for voice in loops.values():
		voice.stream = null
	for voice in voices.values():
		voice.stream = null
	loops.clear()
	voices.clear()
