@tool
class_name SequenceMarker
extends Resource
## Timeline marker. Optional goto target enables simple branching beats.

@export var id: StringName = &""
@export var time: float = 0.0
## If set, reaching this marker jumps playback to the marker with that id.
@export var goto_target_id: StringName = &""
@export var label: String = ""
