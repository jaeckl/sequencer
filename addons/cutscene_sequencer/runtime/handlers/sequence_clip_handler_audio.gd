class_name SequenceClipHandlerAudio
extends SequenceClipHandler


func on_enter(ctx: SequenceClipContext) -> void:
	var clip := ctx.clip
	var node := ctx.target
	if clip.audio_stream == null:
		return
	if node is AudioStreamPlayer:
		var p := node as AudioStreamPlayer
		p.stream = clip.audio_stream
		p.pitch_scale = maxf(clip.rate, 0.0001)
		p.play()
	elif node is AudioStreamPlayer2D:
		var p2 := node as AudioStreamPlayer2D
		p2.stream = clip.audio_stream
		p2.pitch_scale = maxf(clip.rate, 0.0001)
		p2.play()
	elif ctx.player:
		var tmp := AudioStreamPlayer.new()
		tmp.stream = clip.audio_stream
		ctx.player.add_child(tmp)
		tmp.play()
		ctx.player.register_spawned(tmp)


func apply_skip(ctx: SequenceClipContext) -> void:
	var node := ctx.target
	if node is AudioStreamPlayer:
		(node as AudioStreamPlayer).stop()
	elif node is AudioStreamPlayer2D:
		(node as AudioStreamPlayer2D).stop()
