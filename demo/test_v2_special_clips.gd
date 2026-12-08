extends SceneTree
## Headless smoke: Spawn / Method / Signal / Tween / Respawn handlers.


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
	player.wait_started.connect(func(_w): events.append("wait"))
	player.wait_finished.connect(func(_w): events.append("wait_done"))
	player.finished.connect(func(s): events.append("finished:%s" % s))
	actor.beat.connect(func(): events.append("beat"))

	player.play(0.0)
	for _i in 500:
		player._process(1.0 / 60.0)
		if not player.is_playing():
			break

	var spawn_ok := player.get_spawned(&"fx_orb") != null or events.has("finished:false")
	var kinds_ok := SequenceClipRegistry.has_kind(&"spawn") \
		and SequenceClipRegistry.has_kind(&"respawn") \
		and SequenceClipRegistry.has_kind(&"method") \
		and SequenceClipRegistry.has_kind(&"tween")
	var ok := events.has("started") and events.has("wait") and events.has("beat") and kinds_ok
	print("EVENTS=", ",".join(events))
	print("hud=", hud.text)
	print("spawn_ids=", ",".join(player.list_spawn_ids()))
	print("authoring=", ",".join(SequenceClipRegistry.list_authoring_ids()))
	print("SMOKE_OK=", ok and spawn_ok)
	quit(0 if ok else 1)
