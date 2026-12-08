class_name SequenceClipHandlerWait
extends SequenceClipHandler


func on_enter(ctx) -> void:
	var wait = null
	if ctx.clip:
		wait = ctx.clip.wait
	if wait == null:
		return
	if ctx.player:
		ctx.player.begin_scoped_wait(wait, ctx.track)


func apply_skip(ctx) -> void:
	if ctx.player:
		ctx.player.clear_active_wait()
