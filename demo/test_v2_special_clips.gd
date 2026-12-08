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
	var hud := Label.new()
	hud.name = "Status"
	host.add_child(hud)

	var player: SequencePlayer = SequencePlayer.new()
	host.add_child(player)
	player.binding_overrides = {
		&"actor": actor,
		&"hud": hud,
	}

	var seq := SequenceResource.new()
	seq.duration = 3.0
	var track := SequenceTrack.new()
	track.name = "FX"
	track.kind = SequenceTrack.Kind.SCENE
	var method_clip := SequenceClip.new()
	method_clip.id = &"m"
	method_clip.clip_kind = &"method"
	method_clip.start = 0.0
	method_clip.length = 0.2
	method_clip.binding_slot = &"hud"
	method_clip.method_name = &"set_text"
	method_clip.method_argument = "hi"
	track.clips.append(method_clip)
	var spawn_clip := SequenceClip.new()
	spawn_clip.id = &"s"
	spawn_clip.clip_kind = &"spawn"
	spawn_clip.start = 0.3
	spawn_clip.length = 0.2
	spawn_clip.spawn_id = &"fx_orb"
	spawn_clip.binding_slot = &"actor"
	if ResourceLoader.exists("res://demo/anim_source.tscn"):
		spawn_clip.packed_scene = load("res://demo/anim_source.tscn")
	track.clips.append(spawn_clip)
	var sig := SequenceClip.new()
	sig.id = &"sig"
	sig.clip_kind = &"signal"
	sig.start = 0.6
	sig.length = 0.2
	sig.binding_slot = &"actor"
	sig.signal_name = &"beat"
	track.clips.append(sig)
	var tween := SequenceClip.new()
	tween.id = &"tw"
	tween.clip_kind = &"tween"
	tween.start = 0.9
	tween.length = 0.5
	tween.binding_slot = &"actor"
	tween.property_path = "modulate"
	tween.property_from = Color(1, 1, 1, 1)
	tween.property_to = Color(1, 0, 0, 1)
	track.clips.append(tween)
	var respawn := SequenceClip.new()
	respawn.id = &"r"
	respawn.clip_kind = &"respawn"
	respawn.start = 1.5
	respawn.length = 0.2
	respawn.spawn_id = &"fx_orb"
	respawn.binding_slot = &"actor"
	if spawn_clip.packed_scene:
		respawn.packed_scene = spawn_clip.packed_scene
	track.clips.append(respawn)
	seq.tracks.append(track)
	player.sequence = seq

	var events: PackedStringArray = PackedStringArray()
	player.started.connect(func(): events.append("started"))
	player.finished.connect(func(s): events.append("finished:%s" % s))
	actor.beat.connect(func(): events.append("beat"))

	player.play(0.0)
	for _i in 200:
		player._process(1.0 / 60.0)
		if not player.is_playing():
			break

	var spawn_ok := player.get_spawned(&"fx_orb") != null
	var kinds_ok := SequenceClipRegistry.has_kind(&"spawn") \
		and SequenceClipRegistry.has_kind(&"respawn") \
		and SequenceClipRegistry.has_kind(&"method") \
		and SequenceClipRegistry.has_kind(&"tween")
	var ok := events.has("started") and events.has("beat") and kinds_ok and spawn_ok
	print("EVENTS=", ",".join(events))
	print("hud=", hud.text)
	print("spawn_ids=", ",".join(player.list_spawn_ids()))
	print("authoring=", ",".join(SequenceClipRegistry.list_authoring_ids()))
	print("SMOKE_OK=", ok)
	quit(0 if ok else 1)
