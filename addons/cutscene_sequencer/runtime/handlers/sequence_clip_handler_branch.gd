class_name SequenceClipHandlerBranch
extends SequenceClipHandler
## Conditional marker goto (locked §9). Diamond badge in NLE.


func on_enter(ctx) -> void:
	var clip = ctx.clip
	if clip == null or ctx.player == null:
		return
	var take_true := _eval_condition(ctx)
	var target: StringName = clip.branch_true_goto if take_true else clip.branch_false_goto
	if String(target).is_empty():
		push_warning("SequenceClip Branch: empty goto for %s arm" % ("true" if take_true else "false"))
		return
	ctx.player.goto_marker(target)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	# Diamond glyph centered in the block.
	var cx := rect.position.x + minf(rect.size.x * 0.5, 14.0)
	var cy := rect.position.y + rect.size.y * 0.5
	var s := minf(rect.size.y * 0.35, 6.0)
	var col := Color(0.9, 0.85, 0.55, 0.95)
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(cx, cy - s),
		Vector2(cx + s, cy),
		Vector2(cx, cy + s),
		Vector2(cx - s, cy),
	]), col)


func _eval_condition(ctx) -> bool:
	var clip = ctx.clip
	var node: Node = ctx.target
	if clip == null:
		return false
	if String(clip.branch_condition_method).is_empty():
		return not clip.branch_fail_to_false
	if node == null or not node.has_method(clip.branch_condition_method):
		push_warning("SequenceClip Branch: missing condition method")
		return not clip.branch_fail_to_false if clip.branch_fail_to_false else false
	var result = node.call(clip.branch_condition_method)
	return bool(result)
