extends SceneTree
## Reproducible real-time comparison, through the actual game scene and HUD.
var game
var recorder := AudioEffectRecord.new()
var out := ""

func _initialize() -> void:
	run.call_deferred()

func stage(label: String, seconds: float) -> void:
	print("AUDIO_STAGE ",label," t=",Time.get_ticks_msec()," speed=",game.motion.speed," gear=",game.motion.gear)
	await create_timer(seconds).timeout

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://drive.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	await process_frame
	game.sound.set_backgrounded(false)
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	await stage("garage", 1.2)
	game.shop._activate("tab/1")
	await stage("click", 0.3)
	game.shop._activate("tab/2")
	await stage("click", 0.5)
	game.restart()
	await stage("ignition and idle", 2.3)
	game.hud.fingers[123] = "gas"
	await stage("accelerate", 9.0)
	game.hud.fingers.erase(123)
	await stage("coast", 2.0)
	game.hud.fingers[124] = "brake"
	await stage("brake", 2.8)
	game.hud.fingers.erase(124)
	game.pause_drive()
	await stage("pause", 1.0)
	game.enter_garage()
	await stage("garage", 1.2)
	recorder.set_recording_active(false)
	var clip := recorder.get_recording()
	print("AUDIO_CAPTURE ",clip.get_length()," sec, ",clip.data.size()," bytes")
	var err := clip.save_to_wav(out)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0)-1)
	clip=null
	recorder=null
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	quit(err)
