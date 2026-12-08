class_name SequenceClipHandler
extends RefCounted
## Per-kind enter/tick/exit/skip hooks. Register via SequenceClipRegistry (no IoC).


func on_enter(_ctx: SequenceClipContext) -> void:
	pass


func on_tick(_ctx: SequenceClipContext, _local_t: float) -> void:
	pass


func on_exit(_ctx: SequenceClipContext) -> void:
	pass


func apply_skip(_ctx: SequenceClipContext) -> void:
	pass


func apply_cancel(_ctx: SequenceClipContext) -> void:
	pass


## Editor: append inspector controls for this kind (optional).
func build_inspector(_clip: SequenceClip, _parent: Control) -> void:
	pass


## Editor: draw extras on the NLE block (optional).
func draw_clip_chrome(_clip: SequenceClip, _rect: Rect2, _canvas: Control) -> void:
	pass
