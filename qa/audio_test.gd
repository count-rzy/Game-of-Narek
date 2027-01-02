extends SceneTree
var game
const Motion = preload("res://driving/motion.gd")
const Profile = preload("res://world/profile.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL AUDIO ",label)
		failed = true

func tick(frames: int) -> void:
	for i in frames:
		game._physics_process(1.0/60.0)

func run() -> void:
	game = load("res://drive.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var mixer = game.sound
	mixer.set_backgrounded(false)
	check(mixer.mode=="garage" and mixer._voice("garage").playing and not mixer._voice("engine").playing,"garage only")
	for name in mixer.loops:
		var stream: AudioStreamWAV = mixer._voice(name).stream
		check(stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and stream.loop_end>0 and stream.get_length()>0.5,"loop "+name)
		check(stream.format==AudioStreamWAV.FORMAT_16_BITS and not stream.stereo,"compact mono PCM "+name)
		@warning_ignore("integer_division")
		var frames := stream.data.size()/2
		check(stream.loop_end>=1 and stream.loop_end+2<frames,"PCM loop interpolation stays inside padded sample data "+name)
		check(stream.data.decode_s16(2*(stream.loop_end+1))==stream.data.decode_s16(0),"loop interpolation guard mirrors first frame "+name)
		var seam := absf(stream.data.decode_s16(0)-stream.data.decode_s16(2*stream.loop_end))/32768.0
		check(seam<0.035,"loop seam "+name)
		# Run PCM decoder across the actual wrap repeatedly, at varied
		# pitch, with positions close enough to exercise the final frame.
		var playback := stream.instantiate_playback()
		for rate in [0.88, 1.0, 1.14]:
			for repeat in 4:
				playback.start(float(stream.loop_end-160)/stream.mix_rate)
				var block := playback.mix_audio(rate,1024)
				check(block.size()==1024 and playback.is_playing(),"decoder loops through endpoint "+name)
				for stereo_frame in block:
					if not is_finite(stereo_frame.x) or not is_finite(stereo_frame.y):
						check(false,"finite decoder samples "+name)
						break
				playback.stop()
	for name in mixer.voices:
		check(mixer.voices[name].stream.get_length()>0,"effect "+name)
	game.shop._activate("tab/1")
	check(mixer.effects_played.get("click",0)==1,"garage click")
	game.restart()
	check(mixer.mode=="drive" and mixer._voice("engine").playing and not mixer._voice("garage").playing,"ignition")
	check(mixer.effects_played.get("start",0)==1,"start once")
	tick(60)
	var idle: float = mixer._voice("engine").pitch_scale
	game.hud.fingers[1]="gas"
	tick(330)
	check(mixer._voice("engine").pitch_scale>idle+0.035,"RPM pitch follows acceleration")
	check(mixer._voice("engine_idle").volume_db<mixer._voice("engine").volume_db,"real idle/motion crossfade")
	check(mixer._voice("engine").pitch_scale<1.15 and mixer._voice("engine_idle").pitch_scale<1.1,"no exaggerated pitch")
	check(mixer._voice("road").volume_db>-45 and mixer._voice("wind").volume_db>-65,"rolling and wind")
	check(mixer.effects_played.get("shift",0)>0,"gear event")
	# A fully held brake, no transverse slip: the old mixer squealed here.
	var straight := Motion.new(Profile.ALPINE)
	straight.speed = 40.0
	straight.revs = 0.8
	straight.brake_pressure = 1.0
	check(mixer.slip_amount(straight)==0.0,"no artificial hard-brake squeal")
	straight.brake_pressure = 0.0
	straight.heading = 0.10
	straight.lateral = -sin(straight.heading)*straight.speed
	check(mixer.slip_amount(straight)==0.0,"no ordinary steering squeal")
	straight.lateral += 16.0
	var dry_skid: float = mixer.slip_amount(straight)
	check(dry_skid>0.8,"actual loss of grip reacts")
	straight.weather.road_wetness = 1.0
	check(mixer.slip_amount(straight)<dry_skid*0.55,"wet rubber sound quieter")
	straight.shoulder = 1.0
	check(mixer.slip_amount(straight)==0.0,"shoulder doesn't duplicate gravel with squeal")
	var winter := Motion.new(Profile.WINTER)
	winter.speed = 40.0
	winter.heading = 0.1
	winter.lateral = 16.0-sin(winter.heading)*winter.speed
	check(mixer.slip_amount(winter)<dry_skid*0.35,"snow not dry squeal")
	# The high voice can be exercised in isolation without changing physics
	# or the actual QA run's vehicle. It joins only under high rev/load.
	straight.speed = 40.0
	straight.weather.road_wetness = 0.0
	straight.revs = 1.0
	straight.throttle = 1.0
	straight.lateral = 0.0
	straight.heading = 0.0
	straight.shoulder = 0.0
	straight.gear = mixer.previous_gear
	for i in 90:
		mixer.update_drive(1.0/60.0,straight,game.ledger)
	var loaded_db: float = mixer._voice("engine_high").volume_db
	check(loaded_db>-30.0 and mixer._voice("engine_idle").volume_db<-50.0,"high RPM real contact recording joins")
	check(mixer._voice("skid").volume_db<-55.0 and mixer._voice("gravel").volume_db<-55.0,"normal acceleration is free of artificial scrape")
	straight.throttle = 0.0
	for i in 90:
		mixer.update_drive(1.0/60.0,straight,game.ledger)
	check(mixer._voice("engine_high").volume_db<loaded_db-6.0,"lifting gas eases motor loading")
	# Recheck the compact continuous mix using a conservative simultaneous
	# loop bound (sum of full sample peaks multiplied by the runtime gains).
	var maximum := 0.0
	for name in mixer.loops:
		var voice: AudioStreamPlayer = mixer._voice(name)
		var stream: AudioStreamWAV = voice.stream
		var sample_peak := 0.0
		for k in range(0,stream.data.size(),2):
			sample_peak=maxf(sample_peak,absf(stream.data.decode_s16(k))/32768.0)
		maximum+=sample_peak*db_to_linear(voice.volume_db)
	check(maximum<0.55,"continuous mix headroom")
	print("AUDIO_REALISM_OK measured loop peak bound=",maximum)
	var hits: int = mixer.effects_played.get("impact",0)
	game.ledger.impact(1,2.0,false)
	tick(1)
	tick(3)
	check(mixer.effects_played.get("impact",0)==hits+1,"impact only once")
	game.ledger.close_pass()
	tick(2)
	check(mixer.effects_played.get("pass",0)==1,"close pass once")
	game.pause_drive()
	check(mixer.mode=="pause" and not mixer._voice("engine").playing and not mixer._voice("engine_high").playing,"pause stops engine")
	check(not mixer.voices["shift"].playing and not mixer.voices["start"].playing and not mixer.voices["pass"].playing,"pause stops drive one-shots")
	game.pause_drive()
	check(mixer._voice("engine").playing,"resume engine")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.stopped and mixer.backgrounded and not mixer._voice("engine").playing,"background silence")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not mixer.backgrounded and not mixer._voice("engine").playing,"focus does not restart paused drive")
	game.pause_drive()
	game.ledger.impact(1,20.0,true)
	tick(1)
	check(game.stopped and mixer.mode=="crash" and not mixer._voice("engine").playing,"crash ends continuous engine audio")
	check(mixer.effects_played.get("impact",0)==hits+2,"crash sound kept")
	tick(140)
	check(mixer.mode=="pause","crash tail ends")
	game.enter_garage()
	check(mixer._voice("garage").playing and not mixer._voice("engine").playing,"garage return")
	mixer.set_backgrounded(true)
	check(not mixer._voice("garage").playing,"garage backgrounds silently")
	if not failed:
		print("AUDIO_TEST_OK")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.30).timeout
	quit(1 if failed else 0)
