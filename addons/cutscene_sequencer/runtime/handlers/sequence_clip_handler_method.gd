class_name SequenceClipHandlerMethod
extends SequenceClipHandler
## call / callv on enter (optional exit). Never hangs the clock.


func on_enter(ctx) -> void:
	_call_method(ctx, false)


func on_exit(ctx) -> void:
	var clip = ctx.clip
	if clip and clip.method_on_exit:
		_call_method(ctx, true)


func apply_skip(ctx) -> void:
	var clip = ctx.clip
	if clip and clip.run_on_skip:
		_call_method(ctx, false)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 3.0, rect.size.y), Color(0.75, 0.7, 0.45, 0.95))


func _call_method(ctx, _is_exit: bool) -> void:
	var clip = ctx.clip
	var node: Node = ctx.target
	if clip == null or node == null:
		return
	if String(clip.method_name).is_empty():
		push_warning("SequenceClip Method: empty method_name")
		return
	if not node.has_method(clip.method_name):
		push_warning("SequenceClip Method: missing %s.%s" % [node.name, String(clip.method_name)])
		return
	if clip.method_argument.is_empty():
		node.call(clip.method_name)
	else:
		node.call(clip.method_name, clip.method_argument)
