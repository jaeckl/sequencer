class_name SequenceClipHandlerAudio
extends SequenceClipHandler
## Play AudioStream on bound player (or ephemeral child). Volume / bus / fade fields.


func on_enter(ctx) -> void:
	var clip = ctx.clip
	var node: Node = ctx.target
	if clip == null or clip.audio_stream == null:
		return
	if node is AudioStreamPlayer:
		_start_player(node as AudioStreamPlayer, clip)
	elif node is AudioStreamPlayer2D:
		_start_player_2d(node as AudioStreamPlayer2D, clip)
	elif ctx.player:
		var tmp := AudioStreamPlayer.new()
		tmp.stream = clip.audio_stream
		_apply_common(tmp, clip)
		ctx.player.add_child(tmp)
		tmp.play()
		ctx.player.register_spawned(tmp, StringName("audio_%s" % String(clip.id)), false)
		if clip.audio_fade_in > 0.0:
			_fade_in(tmp, clip)


func on_tick(ctx, local_t: float) -> void:
	var clip = ctx.clip
	if clip == null or clip.audio_fade_out <= 0.0:
		return
	var node: Node = ctx.target
	var remaining: float = float(clip.length) - local_t / maxf(float(clip.rate), 0.0001)
	if remaining > float(clip.audio_fade_out):
		return
	var alpha := clampf(remaining / maxf(float(clip.audio_fade_out), 0.0001), 0.0, 1.0)
	var vol := lerpf(-40.0, float(clip.audio_volume_db), alpha)
	if node is AudioStreamPlayer:
		(node as AudioStreamPlayer).volume_db = vol
	elif node is AudioStreamPlayer2D:
		(node as AudioStreamPlayer2D).volume_db = vol


func apply_skip(ctx) -> void:
	var node: Node = ctx.target
	if node is AudioStreamPlayer:
		(node as AudioStreamPlayer).stop()
	elif node is AudioStreamPlayer2D:
		(node as AudioStreamPlayer2D).stop()


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 3.0, rect.size.y), Color(0.9, 0.72, 0.35, 0.95))


func _start_player(p: AudioStreamPlayer, clip) -> void:
	p.stream = clip.audio_stream
	_apply_common(p, clip)
	p.play()
	if clip.audio_fade_in > 0.0:
		_fade_in(p, clip)


func _start_player_2d(p: AudioStreamPlayer2D, clip) -> void:
	p.stream = clip.audio_stream
	p.pitch_scale = maxf(clip.rate, 0.0001)
	p.volume_db = clip.audio_volume_db
	if not String(clip.audio_bus).is_empty():
		p.bus = String(clip.audio_bus)
	p.play()


func _apply_common(p: AudioStreamPlayer, clip) -> void:
	p.pitch_scale = maxf(clip.rate, 0.0001)
	p.volume_db = -40.0 if clip.audio_fade_in > 0.0 else clip.audio_volume_db
	if not String(clip.audio_bus).is_empty():
		p.bus = String(clip.audio_bus)


func _fade_in(p: AudioStreamPlayer, clip) -> void:
	# Lightweight frame-free fade: jump toward target; full Tween deferred to games.
	p.volume_db = clip.audio_volume_db
