class_name SequenceClipHandlerWait
extends SequenceClipHandler


func on_enter(ctx: SequenceClipContext) -> void:
	var wait := ctx.clip.wait
	if wait == null:
		return
	if ctx.player:
		ctx.player.begin_scoped_wait(wait, ctx.track)


func apply_skip(ctx: SequenceClipContext) -> void:
	if ctx.player:
		ctx.player.clear_active_wait()
