@tool
class_name SequenceBinding
extends Resource
## Maps a binding slot name to a default NodePath resolved at play time.

@export var slot_name: StringName = &""
@export var default_path: NodePath = NodePath()
@export var required: bool = true
