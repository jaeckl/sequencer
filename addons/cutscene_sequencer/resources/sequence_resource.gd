@tool
class_name SequenceResource
extends Resource
## Top-level cutscene / sequence: duration, tracks, markers, binding slots.

@export var title: String = "Sequence"
@export var duration: float = 5.0
@export var tracks: Array[SequenceTrack] = []
@export var markers: Array[SequenceMarker] = []
@export var bindings: Array[SequenceBinding] = []
## Timeline-level waits (evaluated when playhead reaches their attached marker time via clip, or listed here with time via triggers).
@export var waits: Array[SequenceWait] = []
@export var triggers: Array[SequenceTrigger] = []
## Explicit sync barriers (WAIT_TRACK_TIME / WAIT_CLOCK / WAIT_EVENT).
@export var sync_points: Array[SequenceSyncPoint] = []


func find_marker(marker_id: StringName) -> SequenceMarker:
	for m in markers:
		if m and m.id == marker_id:
			return m
	return null


func find_binding(slot: StringName) -> SequenceBinding:
	for b in bindings:
		if b and b.slot_name == slot:
			return b
	return null


func missing_required_bindings(resolved: Dictionary) -> PackedStringArray:
	var missing := PackedStringArray()
	for b in bindings:
		if b == null or not b.required:
			continue
		if not resolved.has(b.slot_name) or resolved[b.slot_name] == null:
			missing.append(String(b.slot_name))
	return missing


func ensure_clip_ids() -> void:
	var i := 0
	for track in tracks:
		if track == null:
			continue
		for clip in track.clips:
			if clip == null:
				continue
			if String(clip.id).is_empty():
				clip.id = StringName("clip_%d" % i)
			i += 1
