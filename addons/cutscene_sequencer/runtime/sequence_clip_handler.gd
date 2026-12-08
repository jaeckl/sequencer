class_name SequenceClipHandler
extends RefCounted
## Per-kind enter/tick/exit/skip hooks. Register via SequenceClipRegistry (no IoC).


func on_enter(_ctx) -> void:
	pass


func on_tick(_ctx, _local_t: float) -> void:
	pass


func on_exit(_ctx) -> void:
	pass


func apply_skip(_ctx) -> void:
	pass


func apply_cancel(_ctx) -> void:
	pass


## Editor: append inspector controls for this kind (optional).
func build_inspector(_clip, _parent: Control) -> void:
	pass


## Editor: draw extras on the NLE block (optional).
func draw_clip_chrome(_clip, _rect: Rect2, _canvas: Control) -> void:
	pass
