class_name SequenceClipHandlerCamera
extends SequenceClipHandler


func on_enter(ctx) -> void:
	var clip = ctx.clip
	var cam: Node = ctx.target
	if cam == null and ctx.player and clip:
		var cam_path: NodePath = clip.camera_path if not clip.camera_path.is_empty() else clip.target_path
		cam = ctx.player.resolve_path(cam_path)
	if cam is Camera2D:
		(cam as Camera2D).make_current()
	elif cam is Camera3D:
		(cam as Camera3D).make_current()
