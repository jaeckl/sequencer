class_name SequenceClipHandlerAnimation
extends SequenceClipHandler


func on_enter(ctx) -> void:
	var clip = ctx.clip
	var node: Node = ctx.target
	var track = ctx.track
	if node == null or clip == null or String(clip.animation_name).is_empty():
		return
	if track and track.is_additive():
		if not (node is AnimationMixer):
			push_warning(
				"SequenceTrack Additive requires AnimationMixer (got %s on '%s'); clip '%s' skipped."
				% [node.get_class(), String(node.name), String(clip.id)]
			)
			return
		# Best-effort additive: play on mixer. True skeletal additive blends need AnimationTree.
		_play_mixer(node as AnimationMixer, clip)
		return
	if node is AnimationPlayer:
		var ap := node as AnimationPlayer
		ap.speed_scale = maxf(clip.rate, 0.0001)
		ap.play(clip.animation_name)
	elif node is AnimationMixer:
		_play_mixer(node as AnimationMixer, clip)
	elif node.has_method("play"):
		node.call("play", clip.animation_name)


func apply_skip(ctx) -> void:
	var clip = ctx.clip
	var node: Node = ctx.target
	if node == null or clip == null or String(clip.animation_name).is_empty():
		return
	if node is AnimationPlayer:
		var ap := node as AnimationPlayer
		var anim := ap.get_animation(clip.animation_name)
		if anim:
			ap.play(clip.animation_name)
			ap.seek(anim.length, true)
			ap.pause()
		else:
			ap.stop()
	elif node is AnimationMixer and node.has_method("seek"):
		node.call("seek", 1e6, true)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 3.0, rect.size.y), Color(0.45, 0.65, 0.95, 0.9))


func _play_mixer(mixer: AnimationMixer, clip) -> void:
	if mixer is AnimationPlayer:
		var ap := mixer as AnimationPlayer
		ap.speed_scale = maxf(clip.rate, 0.0001)
		ap.play(clip.animation_name)
	elif mixer.has_method("play"):
		mixer.call("play", clip.animation_name)
