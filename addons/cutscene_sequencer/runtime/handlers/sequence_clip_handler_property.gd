class_name SequenceClipHandlerProperty
extends SequenceClipHandler
## Legacy PROPERTY track alias → Tween behavior.


const _TweenH := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_tween.gd")
var _delegate = _TweenH.new()


func on_enter(ctx) -> void:
	_delegate.on_enter(ctx)


func on_tick(ctx, local_t: float) -> void:
	_delegate.on_tick(ctx, local_t)


func apply_skip(ctx) -> void:
	_delegate.apply_skip(ctx)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	_delegate.draw_clip_chrome(clip, rect, canvas)
