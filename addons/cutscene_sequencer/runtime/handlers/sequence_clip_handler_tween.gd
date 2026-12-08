class_name SequenceClipHandlerTween
extends SequenceClipHandler
## Drive a property from→to over clip length (replaces legacy PROPERTY track).


func on_enter(ctx) -> void:
	var clip = ctx.clip
	var target: Node = ctx.target
	if clip == null or target == null or clip.property_path.is_empty():
		return
	if clip.tween_from_current:
		clip.property_from = target.get_indexed(clip.property_path)


func on_tick(ctx, local_t: float) -> void:
	var clip = ctx.clip
	var target: Node = ctx.target
	if target == null or clip == null or clip.property_path.is_empty():
		return
	var from_v = clip.property_from
	var to_v = clip.property_to
	if from_v == null or to_v == null:
		return
	var dur := maxf(clip.length, 0.0001)
	var alpha := clampf(local_t / dur, 0.0, 1.0)
	if clip.ease_in > 0.0 or clip.ease_out > 0.0:
		var a := alpha
		var s := a * a * (3.0 - 2.0 * a)
		var w := clampf(clip.ease_in + clip.ease_out, 0.0, 2.0) * 0.5
		alpha = lerpf(a, s, w)
	target.set_indexed(clip.property_path, _lerp_variant(from_v, to_v, alpha))


func apply_skip(ctx) -> void:
	var clip = ctx.clip
	var target: Node = ctx.target
	if target == null or clip == null or clip.property_path.is_empty():
		return
	if clip.property_to != null:
		target.set_indexed(clip.property_path, clip.property_to)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 3.0, rect.size.y), Color(0.55, 0.65, 0.85, 0.95))


func _lerp_variant(from_v: Variant, to_v: Variant, alpha: float) -> Variant:
	match typeof(from_v):
		TYPE_FLOAT, TYPE_INT:
			return lerpf(float(from_v), float(to_v), alpha)
		TYPE_VECTOR2:
			return (from_v as Vector2).lerp(to_v as Vector2, alpha)
		TYPE_VECTOR3:
			return (from_v as Vector3).lerp(to_v as Vector3, alpha)
		TYPE_COLOR:
			return (from_v as Color).lerp(to_v as Color, alpha)
		TYPE_STRING:
			return to_v if alpha >= 1.0 else from_v
		_:
			return to_v if alpha >= 1.0 else from_v
