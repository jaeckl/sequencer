class_name SequenceClipHandlerSpawn
extends SequenceClipHandler
## Plain PackedScene.instantiate under parent slot/path. Registers spawn_id for Respawn.


func on_enter(ctx) -> void:
	var clip = ctx.clip
	if clip == null or clip.packed_scene == null or ctx.player == null:
		push_warning("SequenceClip Spawn: missing packed_scene")
		return
	var parent: Node = ctx.target
	if parent == null:
		parent = ctx.player
	var inst: Node = clip.packed_scene.instantiate()
	if not clip.spawn_node_name.is_empty():
		inst.name = clip.spawn_node_name
	parent.add_child(inst)
	var sid: StringName = clip.spawn_id
	if String(sid).is_empty():
		sid = clip.id
	ctx.player.register_spawned(inst, sid, clip.spawn_keep_on_skip)


func apply_skip(ctx) -> void:
	# Ensure instance exists at end state.
	var clip = ctx.clip
	if clip == null or ctx.player == null:
		return
	var sid: StringName = clip.spawn_id if not String(clip.spawn_id).is_empty() else clip.id
	var existing = ctx.player.get_spawned(sid)
	if existing != null and is_instance_valid(existing):
		return
	on_enter(ctx)


func draw_clip_chrome(clip, rect: Rect2, canvas: Control) -> void:
	_draw_kind_tick(canvas, rect, Color(0.45, 0.78, 0.5, 0.95))


func _draw_kind_tick(canvas: Control, rect: Rect2, col: Color) -> void:
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 3.0, rect.size.y), col)
