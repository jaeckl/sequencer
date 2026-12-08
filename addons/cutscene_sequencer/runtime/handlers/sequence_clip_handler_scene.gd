class_name SequenceClipHandlerScene
extends SequenceClipHandler


func on_enter(ctx) -> void:
	var clip = ctx.clip
	if clip == null or clip.packed_scene == null or ctx.player == null:
		return
	var parent: Node = ctx.target
	if parent == null:
		parent = ctx.player
	var inst: Node = clip.packed_scene.instantiate()
	parent.add_child(inst)
	ctx.player.register_spawned(inst)
