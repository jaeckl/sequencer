class_name SequenceClipHandlerSignal
extends SequenceClipHandler


func on_enter(ctx: SequenceClipContext) -> void:
	var clip := ctx.clip
	var node := ctx.target
	if node and not String(clip.signal_name).is_empty() and node.has_signal(clip.signal_name):
		node.emit_signal(clip.signal_name)
