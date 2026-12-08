@tool
class_name SequenceClip
extends Resource
## One clip on a track. Payload fields are interpreted by track kind.

@export var id: StringName = &""
@export var start: float = 0.0
@export var length: float = 1.0
## Playback rate (time stretch). 1.0 = real-time.
@export var rate: float = 1.0
@export_range(0.0, 5.0, 0.01) var ease_in: float = 0.0
@export_range(0.0, 5.0, 0.01) var ease_out: float = 0.0
@export var soft_cut: bool = true
@export var hard_cut: bool = false

## Binding slot used to resolve the target node (preferred over absolute path).
@export var binding_slot: StringName = &""
@export var target_path: NodePath = NodePath()

# --- kind payloads ---
@export var animation_name: StringName = &""
@export var packed_scene: PackedScene
@export var audio_stream: AudioStream
@export var camera_path: NodePath = NodePath()
@export var signal_name: StringName = &""
@export var property_path: String = ""
@export var property_from: Variant = null
@export var property_to: Variant = null

## Optional wait attached to clip enter (blocks timeline until resolved).
@export var wait: SequenceWait
## Optional triggers fired on this clip's enter/exit.
@export var triggers: Array[SequenceTrigger] = []

func end_time() -> float:
	return start + maxf(length, 0.001)


func contains_time(t: float) -> bool:
	return t >= start and t < end_time()
