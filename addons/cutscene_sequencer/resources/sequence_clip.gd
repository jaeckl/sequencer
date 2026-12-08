@tool
class_name SequenceClip
extends Resource
## One clip on a track. `clip_kind` selects the handler (built-in or custom registry id).

@export var id: StringName = &""
## Kind id: &"animation", &"wait", &"audio", … or a custom registered id (e.g. &"my_game/flash").
## Empty = infer from parent track.kind at runtime/editor.
@export var clip_kind: StringName = &""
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
## Optional nested payload for custom clip handlers.
@export var payload: Resource

## Optional wait attached to clip enter (blocks scoped clock until resolved).
## Also used as the Wait clip kind's condition resource.
@export var wait: SequenceWait
## Optional triggers fired on this clip's enter/exit.
@export var triggers: Array[SequenceTrigger] = []


func end_time() -> float:
	return start + maxf(length, 0.001)


func contains_time(t: float) -> bool:
	return t >= start and t < end_time()


## Resolve kind id: explicit clip_kind, else map from track.kind.
func effective_kind(track: SequenceTrack = null) -> StringName:
	if not String(clip_kind).is_empty():
		return clip_kind
	if track == null:
		return &"animation"
	match track.kind:
		SequenceTrack.Kind.ANIMATION:
			return &"animation"
		SequenceTrack.Kind.SCENE:
			return &"scene"
		SequenceTrack.Kind.AUDIO:
			return &"audio"
		SequenceTrack.Kind.CAMERA:
			return &"camera"
		SequenceTrack.Kind.SIGNAL:
			return &"signal"
		SequenceTrack.Kind.PROPERTY:
			return &"property"
	return &"animation"


func is_wait_kind(track: SequenceTrack = null) -> bool:
	return effective_kind(track) == &"wait" or wait != null
