class_name SequenceClipHandlerAnimation
extends SequenceClipHandler


func on_enter(ctx) -> void:
	var clip = ctx.clip
	var node: Node = ctx.target
	if node == null or clip == null or String(clip.animation_name).is_empty():
		return
	if node is AnimationPlayer:
		var ap := node as AnimationPlayer
		ap.speed_scale = maxf(clip.rate, 0.0001)
		ap.play(clip.animation_name)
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
