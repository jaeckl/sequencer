class_name SequenceClipHandlerScene
extends SequenceClipHandler


func on_enter(ctx: SequenceClipContext) -> void:
	var clip := ctx.clip
	if clip.packed_scene == null or ctx.player == null:
		return
	var parent := ctx.target
	if parent == null:
		parent = ctx.player
	var inst := clip.packed_scene.instantiate()
	parent.add_child(inst)
	ctx.player.register_spawned(inst)
