class_name SequenceClipHandlerSignal
extends SequenceClipHandler
## Emit a signal on enter (listen stays on Wait clips).


func on_enter(ctx) -> void:
	_emit(ctx)


func apply_skip(ctx) -> void:
	var clip = ctx.clip
	if clip and clip.run_on_skip:
		_emit(ctx)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 3.0, rect.size.y), Color(0.7, 0.7, 0.78, 0.95))


func _emit(ctx) -> void:
	var clip = ctx.clip
	var node: Node = ctx.target
	if clip == null or node == null:
		return
	if String(clip.signal_name).is_empty():
		push_warning("SequenceClip Signal: empty signal_name")
		return
	if not node.has_signal(clip.signal_name):
		push_warning("SequenceClip Signal: missing %s.%s" % [node.name, String(clip.signal_name)])
		return
	if clip.method_argument.is_empty():
		node.emit_signal(clip.signal_name)
	else:
		node.emit_signal(clip.signal_name, clip.method_argument)
