extends SceneTree
## Headless smoke: Independent clock advances during master Wait.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := Node.new()
	root.add_child(host)

	var player: SequencePlayer = SequencePlayer.new()
	host.add_child(player)

	var seq: SequenceResource = SampleSequenceFactory.build()
	player.sequence = seq

	var events: PackedStringArray = PackedStringArray()
	player.started.connect(func(): events.append("started"))
	player.wait_started.connect(func(_w): events.append("wait_start"))
	player.wait_finished.connect(func(_w): events.append("wait_done"))
	player.finished.connect(func(skipped): events.append("finished:%s" % skipped))

	player.play(0.0)
	# Pump player directly (SceneTree -s does not always idle-process children).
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
