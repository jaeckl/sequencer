class_name SequenceClipHandlerRespawn
extends SequenceClipHandler
## Reposition or re-instantiate a prior Spawn by spawn_id.


func on_enter(ctx) -> void:
	var clip = ctx.clip
	if clip == null or ctx.player == null:
		return
	var sid: StringName = clip.spawn_id
	if String(sid).is_empty():
		push_warning("SequenceClip Respawn: empty spawn_id")
		return
	var n: Node = ctx.player.get_spawned(sid)
	if n == null or not is_instance_valid(n):
		# Re-instantiate if we have a scene.
		if clip.packed_scene == null:
			push_warning("SequenceClip Respawn: unknown id '%s'" % String(sid))
			return
		var parent: Node = ctx.target
		if parent == null:
			parent = ctx.player
		n = clip.packed_scene.instantiate()
		if not clip.spawn_node_name.is_empty():
			n.name = clip.spawn_node_name
		parent.add_child(n)
		ctx.player.register_spawned(n, sid, clip.spawn_keep_on_skip)
	_apply_transform(n, ctx)


func apply_skip(ctx) -> void:
	on_enter(ctx)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 3.0, rect.size.y), Color(0.55, 0.82, 0.55, 0.95))


func _apply_transform(n: Node, ctx) -> void:
	# Optional: snap to target node position (spawn point slot).
	var point: Node = ctx.target
	if point == null or point == n:
		return
	if n is Node2D and point is Node2D:
		(n as Node2D).global_position = (point as Node2D).global_position
	elif n is Node3D and point is Node3D:
		(n as Node3D).global_transform = (point as Node3D).global_transform
	elif n is Control and point is Control:
		(n as Control).global_position = (point as Control).global_position
