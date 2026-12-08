class_name SequenceClipHandlerSequence
extends SequenceClipHandler
## Nested SequenceResource: child SequencePlayer, inherit parent slots by name.


func on_enter(ctx) -> void:
	if ctx.player == null or ctx.clip == null:
		return
	ctx.player.start_nested_sequence(ctx.clip, ctx.track)


func on_exit(ctx) -> void:
	if ctx.player and ctx.clip:
		ctx.player.stop_nested_sequence(ctx.clip.id)


func apply_skip(ctx) -> void:
	if ctx.player and ctx.clip:
		ctx.player.skip_nested_sequence(ctx.clip.id)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	# Inner stripe — nested sequence chrome.
	var col := Color(0.55, 0.7, 0.95, 0.9)
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 3.0, rect.size.y), col)
	var mid_y := rect.position.y + rect.size.y * 0.5
	canvas.draw_line(Vector2(rect.position.x + 6.0, mid_y), Vector2(rect.end.x - 6.0, mid_y), Color(1, 1, 1, 0.18), 1.0)
