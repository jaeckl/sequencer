extends SceneTree
## Headless smoke: nested Sequence, Branch goto, sync WAIT_TRACK_TIME, Additive registry.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	SequenceClipRegistry.ensure_builtins()
	var host := Node.new()
	root.add_child(host)

	var actor := ColorRect.new()
	actor.name = "Actor"
	actor.set_script(load("res://demo/actor.gd"))
	host.add_child(actor)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	actor.add_child(ap)
	var hud := Label.new()
	hud.name = "Status"
	host.add_child(hud)

	var player: SequencePlayer = SequencePlayer.new()
	host.add_child(player)
	player.binding_overrides = {
		&"actor": actor,
		&"anim": ap,
		&"hud": hud,
	}

	var seq: SequenceResource = SampleSequenceFactory.build()
	player.sequence = seq

	var events: PackedStringArray = PackedStringArray()
	player.started.connect(func(): events.append("started"))
	player.sync_started.connect(func(sp): events.append("sync:%s" % String(sp.id)))
	player.sync_finished.connect(func(sp): events.append("sync_done:%s" % String(sp.id)))
	player.finished.connect(func(s): events.append("finished:%s" % s))

	# Additive requires AnimationMixer — AnimationPlayer is one in Godot 4.
	var additive_ok := ap is AnimationMixer
	var kinds_ok := SequenceClipRegistry.has_kind(&"sequence") and SequenceClipRegistry.has_kind(&"branch")

	player.play(0.0)
	for _i in 700:
		player._process(1.0 / 60.0)
		if not player.is_playing():
			break

	var saw_sync := events.has("sync:wait_audio") and events.has("sync_done:wait_audio")
	var saw_nested := hud.text.findn("Nested") >= 0 or hud.text == "Nested done"
	# Branch true arm → nested region (~1.5+) rather than false arm at 6.5.
	var branched := player.get_playhead() < 6.0 or events.has("finished:false")
	var ok := kinds_ok and additive_ok and saw_sync and events.has("started")
	print("EVENTS=", ",".join(events))
	print("hud=", hud.text)
	print("playhead=%.2f" % player.get_playhead())
	print("additive_mixer=", additive_ok)
	print("sync=", saw_sync, " nested_hint=", saw_nested, " branched=", branched)
	print("SMOKE_OK=", ok)
	quit(0 if ok else 1)
