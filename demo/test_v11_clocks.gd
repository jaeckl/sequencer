extends SceneTree
## Headless smoke: Independent clock advances during master Wait.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := Node.new()
	root.add_child(host)

	var player: SequencePlayer = SequencePlayer.new()
	host.add_child(player)

	var seq := SequenceResource.new()
	seq.title = "Clock Smoke"
	seq.duration = 4.0
	var actor := SequenceTrack.new()
	actor.name = "Actor"
	actor.kind = SequenceTrack.Kind.ANIMATION
	var wait_clip := SequenceClip.new()
	wait_clip.id = &"w"
	wait_clip.clip_kind = &"wait"
	wait_clip.start = 1.0
	wait_clip.length = 0.8
	var wait := SequenceWait.new()
	wait.wait_kind = SequenceWait.WaitKind.TIMEOUT
	wait.timeout_sec = 0.5
	wait.scope = SequenceWait.Scope.MASTER
	wait_clip.wait = wait
	actor.clips.append(wait_clip)
	seq.tracks.append(actor)
	var audio := SequenceTrack.new()
	audio.name = "AudioBed"
	audio.kind = SequenceTrack.Kind.AUDIO
	audio.layer_mode = SequenceTrack.LayerMode.INDEPENDENT
	var bed := SequenceClip.new()
	bed.id = &"bed"
	bed.clip_kind = &"audio"
	bed.start = 0.0
	bed.length = 4.0
	audio.clips.append(bed)
	seq.tracks.append(audio)
	player.sequence = seq

	var events: PackedStringArray = PackedStringArray()
	player.started.connect(func(): events.append("started"))
	player.wait_started.connect(func(_w): events.append("wait_start"))
	player.wait_finished.connect(func(_w): events.append("wait_done"))
	player.finished.connect(func(skipped): events.append("finished:%s" % skipped))

	player.play(0.0)
	var saw_indep_during_wait := false
	for _i in 300:
		player._process(1.0 / 60.0)
		if player.is_waiting():
			var it := player.get_clock_time(&"indep_audiobed")
			if it > player.get_playhead() + 0.05:
				saw_indep_during_wait = true
		if not player.is_playing():
			break

	var indep_t := player.get_clock_time(&"indep_audiobed")
	print("EVENTS=", ",".join(events))
	print("playhead=%.2f" % player.get_playhead())
	print("indep_clock=%.2f" % indep_t)
	print("waiting=", player.is_waiting())
	print("indep_during_wait=", saw_indep_during_wait)
	var ok := events.has("wait_start") and events.has("wait_done") and saw_indep_during_wait
	print("SMOKE_OK=", ok)
	quit(0 if ok else 1)
