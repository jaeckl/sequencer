class_name SequenceClipHandlerSignal
extends SequenceClipHandler


func on_enter(ctx) -> void:
	var clip = ctx.clip
	var node: Node = ctx.target
	if node and clip and not String(clip.signal_name).is_empty() and node.has_signal(clip.signal_name):
		node.emit_signal(clip.signal_name)
