@tool
class_name SequenceClip
extends Resource
## One clip on a track. `clip_kind` selects the handler (built-in or custom registry id).

@export var id: StringName = &""
## Kind id: &"animation", &"wait", &"spawn", … or a custom registered id (e.g. &"my_game/flash").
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

# --- Spawn / Respawn ---
## Instance id registered on Spawn for later Respawn / cleanup.
@export var spawn_id: StringName = &""
## If true, keep the spawned instance when the sequence stops / skips (default: ephemeral).
@export var spawn_keep_on_skip: bool = false
## Optional display name applied to the spawned node.
@export var spawn_node_name: String = ""

# --- Method ---
@export var method_name: StringName = &""
@export var method_argument: String = ""
@export var method_on_exit: bool = false
## When true, Method/Signal clips also run during request_skip EndStatePlan.
@export var run_on_skip: bool = false

# --- Tween ---
## If true, Tween reads the current property value as `from` on enter.
@export var tween_from_current: bool = false

# --- Audio ---
@export var audio_bus: StringName = &""
@export var audio_volume_db: float = 0.0
@export_range(0.0, 5.0, 0.01) var audio_fade_in: float = 0.0
@export_range(0.0, 5.0, 0.01) var audio_fade_out: float = 0.0
@export_range(0.0, 5.0, 0.01) var skip_fade_sec: float = 0.0

# --- Nested Sequence ---
@export var nested_sequence: SequenceResource
## Optional library entry name (resolved via parent SequencePlayer.sequence_library).
@export var nested_library_name: StringName = &""
@export var nested_time_scale: float = 1.0

# --- Branch ---
## Method on binding target returning bool (empty → false arm / fail policy).
@export var branch_condition_method: StringName = &""
@export var branch_true_goto: StringName = &""
@export var branch_false_goto: StringName = &""
## If condition missing/errors, take false arm when true.
@export var branch_fail_to_false: bool = true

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
		# Legacy alias: scene → spawn.
		if clip_kind == &"scene":
			return &"spawn"
		if clip_kind == &"property":
			return &"tween"
		return clip_kind
	if track == null:
		return &"animation"
	match track.kind:
		SequenceTrack.Kind.ANIMATION:
			return &"animation"
		SequenceTrack.Kind.SCENE:
			return &"spawn"
		SequenceTrack.Kind.AUDIO:
			return &"audio"
		SequenceTrack.Kind.CAMERA:
			return &"camera"
		SequenceTrack.Kind.SIGNAL:
			return &"signal"
		SequenceTrack.Kind.PROPERTY:
			return &"tween"
	return &"animation"


func is_wait_kind(track: SequenceTrack = null) -> bool:
	return effective_kind(track) == &"wait" or wait != null
