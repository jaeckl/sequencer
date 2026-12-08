class_name SequenceClipHandlerProperty
extends SequenceClipHandler


func on_tick(ctx: SequenceClipContext, local_t: float) -> void:
	var clip := ctx.clip
	var target := ctx.target
	if target == null or clip.property_path.is_empty():
		return
	var dur := maxf(clip.length, 0.0001)
	var alpha := clampf(local_t / dur, 0.0, 1.0)
	if clip.ease_in > 0.0 or clip.ease_out > 0.0:
		var a := alpha
		var s := a * a * (3.0 - 2.0 * a)
		var w := clampf(clip.ease_in + clip.ease_out, 0.0, 2.0) * 0.5
		alpha = lerpf(a, s, w)
	var from_v = clip.property_from
	var to_v = clip.property_to
	if from_v == null or to_v == null:
		return
	target.set_indexed(clip.property_path, _lerp_variant(from_v, to_v, alpha))


func apply_skip(ctx: SequenceClipContext) -> void:
	var clip := ctx.clip
	var target := ctx.target
	if target == null or clip.property_path.is_empty():
		return
	if clip.property_to != null:
		target.set_indexed(clip.property_path, clip.property_to)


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
