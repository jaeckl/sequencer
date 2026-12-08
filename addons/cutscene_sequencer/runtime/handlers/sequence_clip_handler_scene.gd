class_name SequenceClipHandlerScene
extends SequenceClipHandler
## Legacy SCENE track alias → Spawn behavior.


const _Spawn := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_spawn.gd")
var _delegate = _Spawn.new()


func on_enter(ctx) -> void:
	_delegate.on_enter(ctx)


func apply_skip(ctx) -> void:
	_delegate.apply_skip(ctx)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	_delegate.draw_clip_chrome(clip, rect, canvas)
