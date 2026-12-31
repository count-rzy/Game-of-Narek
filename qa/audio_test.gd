extends SceneTree
var game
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
	var hits: int = mixer.effects_played.get("impact",0)
	game.ledger.impact(1,2.0,false)
	tick(1)
	tick(3)
	check(mixer.effects_played.get("impact",0)==hits+1,"impact only once")
	game.ledger.close_pass()
	tick(2)
	check(mixer.effects_played.get("pass",0)==1,"close pass once")
	game.pause_drive()
	check(mixer.mode=="pause" and not mixer._voice("engine").playing,"pause stops engine")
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
